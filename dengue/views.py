"""Vistas y endpoints JSON del backend Django para Dengue NTS N.° 211-MINSA/DGIESP-2024."""

from __future__ import annotations

import json
from functools import wraps
from typing import Any

from django.db import models
from django.http import JsonResponse
from django.shortcuts import render
from django.views.decorators.csrf import ensure_csrf_cookie
from django.views.decorators.http import require_GET, require_POST

import seed_dengue_nts211
from dengue import models as dengue_models
from dengue.models import (
    Comorbilidad,
    CriterioClasificacion,
    CuentaUsuario,
    EsquemaHidratacion,
    GrupoClasificacion,
    MaestroEstablecimiento,
    MaestroPersonal,
    ReferenciaOmsImcLms,
    ReferenciaPresionAnexo12,
    ReferenciaPresionTabla20,
    VademecumMedicamento,
)
from dengue.services.auth_service import (
    AuthServiceError,
    autenticar_usuario,
    cambiar_estado_usuario,
    cambiar_clave,
    consultar_personal_hisminsa_por_dni,
    crear_cuenta_admin,
    listar_cuentas_sistema,
    resetear_clave_usuario,
    serializar_cuenta,
)
from dengue.services.clinical_service import (
    cargar_catalogos_bd,
    clasificar_caso,
    evaluar_datos_paciente,
    evaluar_flujo_urinario,
    generar_plan_manejo,
)

SESSION_USER_KEY = "dengue_username"


def _parse_json_body(request) -> dict[str, Any]:
    if not request.body:
        return {}
    try:
        data = json.loads(request.body.decode("utf-8"))
        return data if isinstance(data, dict) else {}
    except (UnicodeDecodeError, json.JSONDecodeError):
        return {}


def _get_session_account(request) -> CuentaUsuario | None:
    username = request.session.get(SESSION_USER_KEY)
    if not username:
        return None
    return (
        CuentaUsuario.objects.select_related("personal", "establecimiento")
        .filter(username=username, activo=True)
        .first()
    )


def _require_auth(allow_must_change: bool = False, require_admin: bool = False):
    def decorator(view_func):
        @wraps(view_func)
        def wrapper(request, *args, **kwargs):
            cuenta = _get_session_account(request)
            if not cuenta:
                return JsonResponse({"error": "Sesión no iniciada o expirada."}, status=401)
            if not allow_must_change and cuenta.must_change_password:
                return JsonResponse(
                    {"error": "Debe cambiar su clave inicial antes de continuar."},
                    status=403,
                )
            if require_admin and cuenta.rol != CuentaUsuario.Rol.ADMIN:
                return JsonResponse(
                    {"error": "Acceso restringido a administradores."},
                    status=403,
                )
            request.cuenta_actual = cuenta
            return view_func(request, *args, **kwargs)

        return wrapper

    return decorator


@ensure_csrf_cookie
def index_view(request):
    """Renderiza la guía de atención web conectada al backend Django."""
    return render(request, "dengue/index.html")


@require_GET
def health_view(request):
    """Devuelve el estado de la BD y conteos de tablas maestras/fijas."""
    return JsonResponse(
        {
            "status": "ok",
            "tablas": {
                "establecimientos_hisminsa": MaestroEstablecimiento.objects.count(),
                "personal_hisminsa": MaestroPersonal.objects.count(),
                "cuentas_usuario": CuentaUsuario.objects.count(),
                "grupos": GrupoClasificacion.objects.count(),
                "criterios": CriterioClasificacion.objects.count(),
                "comorbilidades": Comorbilidad.objects.count(),
                "esquemas_hidratacion": EsquemaHidratacion.objects.count(),
                "anexo12": ReferenciaPresionAnexo12.objects.count(),
                "tabla20": ReferenciaPresionTabla20.objects.count(),
                "oms_imc_lms": ReferenciaOmsImcLms.objects.count(),
            },
        }
    )


# ------------------------------------------------------------------------------
# ENDPOINTS DE AUTENTICACIÓN Y ADMINISTRACIÓN HISMINSA
# ------------------------------------------------------------------------------


@require_POST
def auth_login_view(request):
    body = _parse_json_body(request)
    try:
        user_data = autenticar_usuario(
            username=body.get("username", ""),
            raw_password=body.get("password", ""),
        )
    except AuthServiceError as exc:
        return JsonResponse({"error": exc.mensaje}, status=exc.status_code)

    request.session[SESSION_USER_KEY] = user_data["username"]
    return JsonResponse({"user": user_data})


@require_POST
def auth_logout_view(request):
    request.session.pop(SESSION_USER_KEY, None)
    request.session.flush()
    return JsonResponse({"ok": True})


@require_GET
def auth_session_view(request):
    cuenta = _get_session_account(request)
    if not cuenta:
        return JsonResponse({"authenticated": False, "user": None})
    return JsonResponse({"authenticated": True, "user": serializar_cuenta(cuenta)})


@require_POST
@_require_auth(allow_must_change=True)
def auth_change_password_view(request):
    body = _parse_json_body(request)
    cuenta = request.cuenta_actual
    try:
        user_data = cambiar_clave(
            username=cuenta.username,
            clave_actual=body.get("clave_actual", ""),
            clave_nueva=body.get("clave_nueva", ""),
            clave_confirmacion=body.get("clave_confirmacion", ""),
            forzado=cuenta.must_change_password,
        )
    except AuthServiceError as exc:
        return JsonResponse({"error": exc.mensaje}, status=exc.status_code)
    return JsonResponse({"user": user_data, "mensaje": "Clave actualizada."})


@require_GET
@_require_auth(require_admin=True)
def auth_personal_dni_view(request, dni: str):
    try:
        info = consultar_personal_hisminsa_por_dni(dni)
    except AuthServiceError as exc:
        return JsonResponse({"error": exc.mensaje}, status=exc.status_code)
    return JsonResponse(info)


@require_GET
@_require_auth(require_admin=True)
def auth_accounts_list_view(request):
    return JsonResponse({"accounts": listar_cuentas_sistema()})


@require_POST
@_require_auth(require_admin=True)
def auth_accounts_create_view(request):
    body = _parse_json_body(request)
    try:
        cuenta = crear_cuenta_admin(
            dni=body.get("dni", ""),
            rol=body.get("rol", "usuario"),
            creado_por=request.cuenta_actual.username,
            codigo_unico=body.get("codigo_unico"),
            estrategia=body.get("estrategia", "DNI"),
        )
    except AuthServiceError as exc:
        return JsonResponse({"error": exc.mensaje}, status=exc.status_code)
    return JsonResponse({"account": cuenta}, status=201)


@require_POST
@_require_auth(require_admin=True)
def auth_accounts_reset_view(request, username: str):
    try:
        cuenta = resetear_clave_usuario(username, request.cuenta_actual.username)
    except AuthServiceError as exc:
        return JsonResponse({"error": exc.mensaje}, status=exc.status_code)
    return JsonResponse({"account": cuenta})


@require_POST
@_require_auth(require_admin=True)
def auth_accounts_toggle_view(request, username: str):
    try:
        cuenta = cambiar_estado_usuario(username, request.cuenta_actual.username)
    except AuthServiceError as exc:
        return JsonResponse({"error": exc.mensaje}, status=exc.status_code)
    return JsonResponse({"account": cuenta})


@require_POST
@_require_auth(require_admin=True)
def auth_accounts_sync_hisminsa_view(request):
    body = _parse_json_body(request)
    estrategia = body.get("estrategia", "DNI")
    try:
        resumen = seed_dengue_nts211.sincronizar_credenciales_hisminsa(
            dengue_models,
            estrategia_usuario=estrategia,
        )
    except ValueError as exc:
        return JsonResponse({"error": str(exc)}, status=400)
    return JsonResponse({"resumen": resumen})


# ------------------------------------------------------------------------------
# ENDPOINTS CLÍNICOS NTS 211 Y CATÁLOGOS FIJOS
# ------------------------------------------------------------------------------


@require_GET
def catalogos_view(request):
    """Retorna todas las tablas de data fija desde la base de datos."""
    return JsonResponse(cargar_catalogos_bd())


@require_POST
@_require_auth()
def evaluar_datos_view(request):
    body = _parse_json_body(request)
    try:
        calculos = evaluar_datos_paciente(body)
    except ValueError as exc:
        return JsonResponse({"error": str(exc)}, status=400)
    return JsonResponse({"calculos": calculos})


@require_POST
@_require_auth()
def evaluar_clasificacion_view(request):
    body = _parse_json_body(request)
    try:
        calculos = body.get("calculos") or evaluar_datos_paciente(body.get("datos", body))
        clasif = clasificar_caso(calculos, body)
    except ValueError as exc:
        return JsonResponse({"error": str(exc)}, status=400)
    return JsonResponse({"calculos": calculos, "clasificacion": clasif})


@require_POST
@_require_auth()
def evaluar_plan_view(request):
    body = _parse_json_body(request)
    try:
        calculos = body.get("calculos") or evaluar_datos_paciente(body.get("datos", body))
        clasif = body.get("clasificacion") or clasificar_caso(calculos, body)
        plan = generar_plan_manejo(
            calculos,
            clasif,
            presentacion_codigo=body.get("presentacion_codigo", "24"),
        )
    except ValueError as exc:
        return JsonResponse({"error": str(exc)}, status=400)
    return JsonResponse({"calculos": calculos, "clasificacion": clasif, "plan": plan})


@require_POST
@_require_auth()
def evaluar_flujo_urinario_view(request):
    body = _parse_json_body(request)
    try:
        res = evaluar_flujo_urinario(
            diuresis_ml=float(body.get("diuresis_ml", -1)),
            horas=float(body.get("horas", 0)),
            peso_real_kg=float(body.get("peso_real_kg", 0)),
        )
    except (TypeError, ValueError) as exc:
        return JsonResponse({"error": str(exc)}, status=400)
    return JsonResponse(res)


@require_POST
@_require_auth()
def evaluar_completo_view(request):
    """Evalúa Paso 1 + Paso 2 + Paso 3 en una sola llamada."""
    body = _parse_json_body(request)
    try:
        cat = cargar_catalogos_bd()
        calculos = evaluar_datos_paciente(body.get("datos", body), catalog=cat)
        clasif = clasificar_caso(calculos, body.get("clasificacion_input", body), catalog=cat)
        plan = generar_plan_manejo(
            calculos,
            clasif,
            presentacion_codigo=body.get("presentacion_codigo", "24"),
            catalog=cat,
        )
    except ValueError as exc:
        return JsonResponse({"error": str(exc)}, status=400)
    return JsonResponse({"calculos": calculos, "clasificacion": clasif, "plan": plan})


# ------------------------------------------------------------------------------
# ENDPOINTS DE VADEMÉCUM DEL DENGUE
# ------------------------------------------------------------------------------

_VADEM_CAMPOS_EDITABLES = {
    "nombre", "principio_activo", "tipo_uso", "via",
    "grupo_id", "poblacion_id", "fase_id",
    "indicacion", "dosis_descripcion",
    "contraindicaciones_texto", "precauciones_texto",
    "activo", "orden",
}

_VADEM_CHOICES_VALIDOS = {
    "tipo_uso": {c[0] for c in VademecumMedicamento.TipoUso.choices},
    "via": {c[0] for c in VademecumMedicamento.Via.choices},
}


def _serializar_medicamento(m: VademecumMedicamento) -> dict:
    return {
        "id": m.id,
        "nombre": m.nombre,
        "principio_activo": m.principio_activo,
        "origen": m.origen,
        "tipo_uso": m.tipo_uso,
        "via": m.via,
        "grupo_id": m.grupo_id,
        "poblacion_id": m.poblacion_id,
        "fase_id": m.fase_id,
        "indicacion": m.indicacion,
        "dosis_descripcion": m.dosis_descripcion,
        "contraindicaciones_texto": m.contraindicaciones_texto,
        "precauciones_texto": m.precauciones_texto,
        "activo": m.activo,
        "orden": m.orden,
        "creado_en": m.creado_en.isoformat() if m.creado_en else None,
        "modificado_en": m.modificado_en.isoformat() if m.modificado_en else None,
        "modificado_por": m.modificado_por,
    }


def _validar_payload_vademecum(body: dict, es_nuevo: bool = True) -> list[str]:
    """Valida los campos del payload y retorna lista de errores."""
    errores = []
    if es_nuevo:
        if not str(body.get("nombre", "")).strip():
            errores.append("El campo 'nombre' es obligatorio.")
        if not str(body.get("principio_activo", "")).strip():
            errores.append("El campo 'principio_activo' es obligatorio.")
        if not str(body.get("indicacion", "")).strip():
            errores.append("El campo 'indicacion' es obligatorio.")

    for campo, validos in _VADEM_CHOICES_VALIDOS.items():
        val = body.get(campo)
        if val is not None and val not in validos:
            errores.append(f"El valor '{val}' no es válido para '{campo}'. Opciones: {sorted(validos)}.")

    grupo_id = body.get("grupo_id")
    if grupo_id is not None and not GrupoClasificacion.objects.filter(codigo=grupo_id).exists():
        errores.append(f"El grupo '{grupo_id}' no existe.")

    from dengue.models import CategoriaPoblacion, FaseEnfermedad
    pob_id = body.get("poblacion_id")
    if pob_id is not None and not CategoriaPoblacion.objects.filter(codigo=pob_id).exists():
        errores.append(f"La población '{pob_id}' no existe.")

    fase_id = body.get("fase_id")
    if fase_id is not None and not FaseEnfermedad.objects.filter(codigo=fase_id).exists():
        errores.append(f"La fase '{fase_id}' no existe.")

    return errores


@require_GET
def vademecum_list_view(request):
    """
    Lista los medicamentos del Vademécum con filtros opcionales.

    Query params:
      grupo       — código del GrupoClasificacion (A, B1, B2, C)
      poblacion   — código de CategoriaPoblacion (ADU, NINO, GEST, AM)
      fase        — código de FaseEnfermedad
      tipo_uso    — INDICADO | CONTRAINDICADO | PRECAUCION
      origen      — NTS | CUSTOM
      activo      — true | false (por defecto solo activos)
      buscar      — texto libre en nombre o principio activo
    """
    qs = VademecumMedicamento.objects.select_related("grupo", "poblacion", "fase")

    grupo = request.GET.get("grupo")
    if grupo:
        qs = qs.filter(models.Q(grupo_id=grupo) | models.Q(grupo__isnull=True))

    poblacion = request.GET.get("poblacion")
    if poblacion:
        qs = qs.filter(models.Q(poblacion_id=poblacion) | models.Q(poblacion__isnull=True))

    fase = request.GET.get("fase")
    if fase:
        qs = qs.filter(models.Q(fase_id=fase) | models.Q(fase__isnull=True))

    tipo_uso = request.GET.get("tipo_uso")
    if tipo_uso:
        qs = qs.filter(tipo_uso=tipo_uso)

    origen = request.GET.get("origen")
    if origen:
        qs = qs.filter(origen=origen)

    activo_param = request.GET.get("activo", "true").lower()
    if activo_param == "false":
        qs = qs.filter(activo=False)
    elif activo_param == "all":
        pass  # sin filtro
    else:
        qs = qs.filter(activo=True)

    buscar = request.GET.get("buscar", "").strip()
    if buscar:
        qs = qs.filter(
            models.Q(nombre__icontains=buscar) | models.Q(principio_activo__icontains=buscar)
        )

    medicamentos = [_serializar_medicamento(m) for m in qs.order_by("orden", "tipo_uso", "nombre")]
    return JsonResponse({"medicamentos": medicamentos, "total": len(medicamentos)})


@require_GET
def vademecum_detail_view(request, med_id: int):
    """Retorna el detalle de un medicamento del Vademécum."""
    try:
        med = VademecumMedicamento.objects.select_related("grupo", "poblacion", "fase").get(pk=med_id)
    except VademecumMedicamento.DoesNotExist:
        return JsonResponse({"error": "Medicamento no encontrado."}, status=404)
    return JsonResponse({"medicamento": _serializar_medicamento(med)})


@require_POST
@_require_auth(require_admin=True)
def vademecum_create_view(request):
    """Crea un medicamento personalizado (CUSTOM) en el Vademécum. Solo administradores."""
    body = _parse_json_body(request)
    errores = _validar_payload_vademecum(body, es_nuevo=True)
    if errores:
        return JsonResponse({"errores": errores}, status=400)

    med = VademecumMedicamento(
        nombre=str(body["nombre"]).strip(),
        principio_activo=str(body["principio_activo"]).strip(),
        origen=VademecumMedicamento.Origen.CUSTOM,
        tipo_uso=body.get("tipo_uso", VademecumMedicamento.TipoUso.INDICADO),
        via=body.get("via", VademecumMedicamento.Via.ORAL),
        grupo_id=body.get("grupo_id") or None,
        poblacion_id=body.get("poblacion_id") or None,
        fase_id=body.get("fase_id") or None,
        indicacion=str(body.get("indicacion", "")).strip(),
        dosis_descripcion=str(body.get("dosis_descripcion", "")).strip(),
        contraindicaciones_texto=str(body.get("contraindicaciones_texto", "")).strip(),
        precauciones_texto=str(body.get("precauciones_texto", "")).strip(),
        activo=bool(body.get("activo", True)),
        orden=int(body.get("orden", 0)),
        modificado_por=request.cuenta_actual.username,
    )
    med.save()
    return JsonResponse({"medicamento": _serializar_medicamento(med)}, status=201)


@require_POST
@_require_auth(require_admin=True)
def vademecum_update_view(request, med_id: int):
    """
    Actualiza un medicamento del Vademécum.
    - origen=CUSTOM: se pueden editar todos los campos.
    - origen=NTS   : solo se puede cambiar el campo 'activo' (activar/desactivar).
    """
    try:
        med = VademecumMedicamento.objects.get(pk=med_id)
    except VademecumMedicamento.DoesNotExist:
        return JsonResponse({"error": "Medicamento no encontrado."}, status=404)

    body = _parse_json_body(request)

    if med.origen == VademecumMedicamento.Origen.NTS:
        # Para registros de la norma solo se permite cambiar el estado activo
        campos_intentados = set(body.keys()) - {"activo"}
        if campos_intentados:
            return JsonResponse(
                {
                    "error": (
                        "Los medicamentos de la NTS solo permiten cambiar el campo 'activo'. "
                        f"Campos no permitidos: {sorted(campos_intentados)}."
                    )
                },
                status=400,
            )
        if "activo" in body:
            med.activo = bool(body["activo"])
            med.modificado_por = request.cuenta_actual.username
            med.save(update_fields=["activo", "modificado_en", "modificado_por"])
        return JsonResponse({"medicamento": _serializar_medicamento(med)})

    # Para registros CUSTOM se validan y aplican todos los campos enviados
    errores = _validar_payload_vademecum(body, es_nuevo=False)
    if errores:
        return JsonResponse({"errores": errores}, status=400)

    campos_actualizados = ["modificado_en", "modificado_por"]
    mapeo = {
        "nombre": ("nombre", lambda v: str(v).strip()),
        "principio_activo": ("principio_activo", lambda v: str(v).strip()),
        "tipo_uso": ("tipo_uso", str),
        "via": ("via", str),
        "grupo_id": ("grupo_id", lambda v: v or None),
        "poblacion_id": ("poblacion_id", lambda v: v or None),
        "fase_id": ("fase_id", lambda v: v or None),
        "indicacion": ("indicacion", lambda v: str(v).strip()),
        "dosis_descripcion": ("dosis_descripcion", lambda v: str(v).strip()),
        "contraindicaciones_texto": ("contraindicaciones_texto", lambda v: str(v).strip()),
        "precauciones_texto": ("precauciones_texto", lambda v: str(v).strip()),
        "activo": ("activo", bool),
        "orden": ("orden", int),
    }
    for clave_body, (attr, cast) in mapeo.items():
        if clave_body in body:
            setattr(med, attr, cast(body[clave_body]))
            campos_actualizados.append(attr)

    med.modificado_por = request.cuenta_actual.username
    med.save(update_fields=list(set(campos_actualizados)))
    return JsonResponse({"medicamento": _serializar_medicamento(med)})


@require_POST
@_require_auth(require_admin=True)
def vademecum_delete_view(request, med_id: int):
    """
    Elimina un medicamento CUSTOM del Vademécum.
    Los registros de origen NTS no pueden eliminarse; use 'activo=false' para desactivarlos.
    """
    try:
        med = VademecumMedicamento.objects.get(pk=med_id)
    except VademecumMedicamento.DoesNotExist:
        return JsonResponse({"error": "Medicamento no encontrado."}, status=404)

    if med.origen == VademecumMedicamento.Origen.NTS:
        return JsonResponse(
            {"error": "Los medicamentos de la NTS no pueden eliminarse. Use 'activo=false' para desactivarlos."},
            status=400,
        )

    med.delete()
    return JsonResponse({"ok": True, "eliminado_id": med_id})
