"""
Servicio de autenticación, cambio de clave y gestión de cuentas unido a HISMINSA
(MAESTRO_PERSONAL + MAESTRO_ESTABLECIMIENTO).

Regla clave:
  - La contraseña inicial es siempre el Codigo_Unico del establecimiento asignado.
  - Al primer ingreso (must_change_password=True), el usuario debe cambiar la clave.
"""

from __future__ import annotations

import hashlib
import re
from datetime import timedelta
from typing import Any

from django.contrib.auth.hashers import make_password
from django.db import transaction
from django.utils import timezone

from dengue.models import CuentaUsuario, MaestroEstablecimiento, MaestroPersonal

MAX_INTENTOS_FALLIDOS = 5
SEGUNDOS_BLOQUEO = 30
MIN_LONGITUD_CLAVE = 8
DNI_RE = re.compile(r"^\d{8}$")


class AuthServiceError(Exception):
    """Error controlado de autenticación o gestión de cuentas."""

    def __init__(self, mensaje: str, status_code: int = 400):
        super().__init__(mensaje)
        self.mensaje = mensaje
        self.status_code = status_code


def serializar_cuenta(cuenta: CuentaUsuario) -> dict[str, Any]:
    """Serializa una cuenta con sus datos vinculados de personal y establecimiento HISMINSA."""
    pers = cuenta.personal
    est = cuenta.establecimiento
    nombre_completo = (
        f"{pers.apellido_paterno_personal} {pers.apellido_materno_personal}, {pers.nombres_personal}".strip(" ,")
        if pers
        else ("Administrador del Sistema" if cuenta.rol == CuentaUsuario.Rol.ADMIN else "Cuenta Institucional")
    )
    return {
        "username": cuenta.username,
        "tipo_usuario_login": cuenta.tipo_usuario_login,
        "rol": cuenta.rol,
        "must_change_password": cuenta.must_change_password,
        "activo": cuenta.activo,
        "ultimo_acceso": cuenta.ultimo_acceso.isoformat() if cuenta.ultimo_acceso else None,
        "fecha_cambio_clave": cuenta.fecha_cambio_clave.isoformat() if cuenta.fecha_cambio_clave else None,
        "creado_en": cuenta.creado_en.isoformat() if cuenta.creado_en else None,
        "creado_por": cuenta.creado_por,
        "personal": (
            {
                "id_personal": pers.id_personal,
                "numero_documento": pers.numero_documento,
                "nombre_completo": nombre_completo,
                "numero_colegiatura": pers.numero_colegiatura,
            }
            if pers
            else None
        ),
        "establecimiento": (
            {
                "id_establecimiento": est.id_establecimiento,
                "codigo_unico": est.codigo_unico,
                "nombre_establecimiento": est.nombre_establecimiento,
                "categoria": est.categoria_establecimiento,
                "red": est.red,
                "microred": est.microred,
            }
            if est
            else (
                {"codigo_unico": cuenta.codigo_unico, "nombre_establecimiento": ""}
                if cuenta.codigo_unico
                else None
            )
        ),
        "nombre_mostrar": nombre_completo,
    }


def _verificar_clave_cuenta(cuenta: CuentaUsuario, raw_password: str) -> bool:
    """Verifica PBKDF2 de Django, SHA-256 heredado del HTML o clave inicial SQL Codigo_Unico."""
    if cuenta.verify_password(raw_password):
        return True

    if cuenta.salt and cuenta.password_hash_sha256:
        digest = hashlib.sha256(f"{cuenta.salt}:{raw_password}".encode("utf-8")).hexdigest()
        if digest == cuenta.password_hash_sha256:
            cuenta.password = make_password(raw_password)
            cuenta.save(update_fields=["password"])
            return True

    # Respaldo para filas insertadas por SQL directo con password = Codigo_Unico sin hash previo
    if (
        cuenta.must_change_password
        and cuenta.establecimiento
        and raw_password == cuenta.establecimiento.codigo_unico.strip()
        and cuenta.password == cuenta.establecimiento.codigo_unico.strip()
    ):
        cuenta.set_password_completa(raw_password, must_change=True)
        cuenta.save(update_fields=["password", "salt", "password_hash_sha256"])
        return True

    return False


def _autoaprovisionar_desde_hisminsa(username: str, raw_password: str) -> CuentaUsuario | None:
    """
    Si el usuario existe en MAESTRO_PERSONAL + MAESTRO_ESTABLECIMIENTO y la clave
    ingresada coincide con Codigo_Unico, crea su cuenta automáticamente con
    must_change_password=True.
    """
    personal = None
    est = None
    tipo = CuentaUsuario.TipoUsuarioLogin.DNI

    if "_" in username:
        cod_est, doc = username.split("_", 1)
        personal = (
            MaestroPersonal.objects.select_related("establecimiento")
            .filter(
                numero_documento=doc.strip(),
                establecimiento__codigo_unico=cod_est.strip(),
            )
            .first()
        )
        tipo = CuentaUsuario.TipoUsuarioLogin.COMPUESTO
    else:
        personal = (
            MaestroPersonal.objects.select_related("establecimiento")
            .filter(
                numero_documento=username,
                establecimiento__isnull=False,
            )
            .first()
        )
        if not personal:
            personal = (
                MaestroPersonal.objects.select_related("establecimiento")
                .filter(
                    numero_colegiatura=username,
                    establecimiento__isnull=False,
                )
                .first()
            )
            if personal:
                tipo = CuentaUsuario.TipoUsuarioLogin.COLEGIATURA

    if personal and personal.establecimiento:
        est = personal.establecimiento
    else:
        est = MaestroEstablecimiento.objects.filter(codigo_unico=username).first()
        if est:
            tipo = CuentaUsuario.TipoUsuarioLogin.CODIGO_UNICO

    if not est or raw_password != est.codigo_unico.strip():
        return None

    with transaction.atomic():
        cuenta = CuentaUsuario(
            username=username,
            tipo_usuario_login=tipo,
            personal=personal,
            establecimiento=est,
            rol=CuentaUsuario.Rol.USUARIO,
            activo=True,
            creado_por="hisminsa_auto",
        )
        cuenta.set_initial_password_from_establecimiento()
        cuenta.save()
        return cuenta


def autenticar_usuario(username: str, raw_password: str) -> dict[str, Any]:
    """Autentica al usuario y gestiona bloqueo temporal, HISMINSA y primer ingreso."""
    u = (username or "").strip()
    p = raw_password or ""
    if not u or not p:
        raise AuthServiceError("Ingrese usuario y clave.", status_code=400)

    cuenta = (
        CuentaUsuario.objects.select_related("personal", "establecimiento")
        .filter(username__iexact=u)
        .first()
    )

    if cuenta is None:
        cuenta = _autoaprovisionar_desde_hisminsa(u, p)

    if cuenta is None:
        raise AuthServiceError("Usuario o clave incorrectos.", status_code=401)

    ahora = timezone.now()
    if cuenta.bloqueado_hasta and ahora < cuenta.bloqueado_hasta:
        raise AuthServiceError(
            "Demasiados intentos. Espere unos segundos e intente de nuevo.",
            status_code=429,
        )

    if not _verificar_clave_cuenta(cuenta, p):
        cuenta.intentos_fallidos += 1
        if cuenta.intentos_fallidos >= MAX_INTENTOS_FALLIDOS:
            cuenta.bloqueado_hasta = ahora + timedelta(seconds=SEGUNDOS_BLOQUEO)
        cuenta.save(update_fields=["intentos_fallidos", "bloqueado_hasta"])
        raise AuthServiceError("Usuario o clave incorrectos.", status_code=401)

    if not cuenta.activo:
        raise AuthServiceError(
            "La cuenta está desactivada. Comuníquese con el administrador.",
            status_code=403,
        )

    cuenta.intentos_fallidos = 0
    cuenta.bloqueado_hasta = None
    cuenta.ultimo_acceso = ahora
    cuenta.save(update_fields=["intentos_fallidos", "bloqueado_hasta", "ultimo_acceso"])

    return serializar_cuenta(cuenta)


def cambiar_clave(
    username: str,
    clave_actual: str,
    clave_nueva: str,
    clave_confirmacion: str,
    forzado: bool = False,
) -> dict[str, Any]:
    """Actualiza la clave validando reglas de seguridad y evitando reutilizar DNI/Codigo_Unico."""
    cuenta = (
        CuentaUsuario.objects.select_related("personal", "establecimiento")
        .filter(username=username)
        .first()
    )
    if not cuenta:
        raise AuthServiceError("Cuenta no encontrada.", status_code=404)

    if not forzado and not _verificar_clave_cuenta(cuenta, clave_actual or ""):
        raise AuthServiceError("La clave actual no es correcta.", status_code=400)

    if len(clave_nueva or "") < MIN_LONGITUD_CLAVE:
        raise AuthServiceError(
            f"La nueva clave debe tener al menos {MIN_LONGITUD_CLAVE} caracteres.",
            status_code=400,
        )

    if clave_nueva != clave_confirmacion:
        raise AuthServiceError("Las dos claves nuevas no coinciden.", status_code=400)

    if clave_nueva == cuenta.username:
        raise AuthServiceError("La nueva clave no puede ser igual al usuario.", status_code=400)

    if cuenta.personal and clave_nueva == cuenta.personal.numero_documento:
        raise AuthServiceError("La nueva clave no puede ser igual al DNI.", status_code=400)

    if cuenta.establecimiento and clave_nueva == cuenta.establecimiento.codigo_unico.strip():
        raise AuthServiceError(
            "La nueva clave no puede ser igual al Código Único del establecimiento.",
            status_code=400,
        )

    if _verificar_clave_cuenta(cuenta, clave_nueva):
        raise AuthServiceError("La nueva clave debe ser distinta de la actual.", status_code=400)

    cuenta.set_password_completa(clave_nueva, must_change=False)
    cuenta.save(
        update_fields=[
            "password",
            "salt",
            "password_hash_sha256",
            "must_change_password",
            "fecha_cambio_clave",
        ]
    )
    return serializar_cuenta(cuenta)


def consultar_personal_hisminsa_por_dni(dni: str) -> dict[str, Any]:
    """Consulta el personal en MAESTRO_PERSONAL unido a MAESTRO_ESTABLECIMIENTO."""
    d = (dni or "").strip()
    if not DNI_RE.match(d):
        raise AuthServiceError("El DNI debe tener 8 dígitos.", status_code=400)

    pers = (
        MaestroPersonal.objects.select_related("establecimiento")
        .filter(numero_documento=d)
        .first()
    )
    cuenta = CuentaUsuario.objects.filter(username=d).first()
    return {
        "dni": d,
        "encontrado_hisminsa": pers is not None,
        "ya_tiene_cuenta": cuenta is not None,
        "personal": (
            {
                "id_personal": pers.id_personal,
                "nombre_completo": f"{pers.apellido_paterno_personal} {pers.apellido_materno_personal}, {pers.nombres_personal}".strip(" ,"),
                "numero_colegiatura": pers.numero_colegiatura,
                "codigo_unico": pers.establecimiento.codigo_unico if pers.establecimiento else None,
                "nombre_establecimiento": pers.establecimiento.nombre_establecimiento if pers.establecimiento else None,
            }
            if pers
            else None
        ),
    }


def crear_cuenta_admin(
    dni: str,
    rol: str,
    creado_por: str,
    codigo_unico: str | None = None,
    estrategia: str = "DNI",
) -> dict[str, Any]:
    """
    Crea una cuenta desde el panel administrador.
    Si el personal o código único existe en HISMINSA, asigna Codigo_Unico como clave inicial.
    """
    d = (dni or "").strip()
    if not DNI_RE.match(d):
        raise AuthServiceError("El DNI debe tener 8 dígitos.", status_code=400)

    if rol not in (CuentaUsuario.Rol.USUARIO, CuentaUsuario.Rol.ADMIN):
        raise AuthServiceError("Rol no válido.", status_code=400)

    pers = (
        MaestroPersonal.objects.select_related("establecimiento")
        .filter(numero_documento=d)
        .first()
    )
    est = None
    if codigo_unico:
        est = MaestroEstablecimiento.objects.filter(codigo_unico=codigo_unico.strip()).first()
        if not est:
            raise AuthServiceError("El Código Único de establecimiento indicado no existe.", status_code=404)
    elif pers and pers.establecimiento:
        est = pers.establecimiento

    estr = (estrategia or "DNI").upper()
    if estr == "COMPUESTO" and est:
        username = f"{est.codigo_unico.strip()}_{d}"
        tipo = CuentaUsuario.TipoUsuarioLogin.COMPUESTO
    elif estr == "CODIGO_UNICO" and est:
        username = est.codigo_unico.strip()
        tipo = CuentaUsuario.TipoUsuarioLogin.CODIGO_UNICO
    elif estr == "COLEGIATURA" and pers and pers.numero_colegiatura:
        username = pers.numero_colegiatura.strip()
        tipo = CuentaUsuario.TipoUsuarioLogin.COLEGIATURA
    else:
        username = d
        tipo = CuentaUsuario.TipoUsuarioLogin.DNI

    if CuentaUsuario.objects.filter(username=username).exists():
        raise AuthServiceError(f"Ya existe una cuenta con el usuario {username}.", status_code=409)

    cuenta = CuentaUsuario(
        username=username,
        tipo_usuario_login=tipo,
        personal=pers,
        establecimiento=est,
        rol=rol,
        activo=True,
        creado_por=creado_por,
    )
    if est and est.codigo_unico:
        clave_inicial_tipo = "Codigo_Unico del establecimiento"
        cuenta.set_initial_password_from_establecimiento()
    else:
        clave_inicial_tipo = "el mismo DNI (sin establecimiento vinculado)"
        cuenta.set_password_completa(d, must_change=True)
    cuenta.save()

    res = serializar_cuenta(cuenta)
    res["clave_inicial_origen"] = clave_inicial_tipo
    return res


def resetear_clave_usuario(username_objetivo: str, ejecutado_por: str) -> dict[str, Any]:
    """Restablece la clave al Codigo_Unico del establecimiento (o DNI si no tiene sede)."""
    if username_objetivo == ejecutado_por:
        raise AuthServiceError("No puede resetear su propia cuenta desde este panel.", status_code=400)

    cuenta = (
        CuentaUsuario.objects.select_related("personal", "establecimiento")
        .filter(username=username_objetivo)
        .first()
    )
    if not cuenta:
        raise AuthServiceError("Cuenta no encontrada.", status_code=404)

    if cuenta.establecimiento and cuenta.establecimiento.codigo_unico:
        cuenta.set_initial_password_from_establecimiento()
        origen = f"Codigo_Unico ({cuenta.establecimiento.codigo_unico})"
    elif cuenta.personal and cuenta.personal.numero_documento:
        cuenta.set_password_completa(cuenta.personal.numero_documento, must_change=True)
        origen = "DNI del personal"
    else:
        cuenta.set_password_completa(cuenta.username, must_change=True)
        origen = "el mismo usuario"

    cuenta.intentos_fallidos = 0
    cuenta.bloqueado_hasta = None
    cuenta.save(
        update_fields=[
            "password",
            "salt",
            "password_hash_sha256",
            "must_change_password",
            "intentos_fallidos",
            "bloqueado_hasta",
        ]
    )
    data = serializar_cuenta(cuenta)
    data["clave_restablecida_a"] = origen
    return data


def cambiar_estado_usuario(username_objetivo: str, ejecutado_por: str) -> dict[str, Any]:
    """Activa o desactiva una cuenta de usuario."""
    if username_objetivo == ejecutado_por:
        raise AuthServiceError("No puede desactivar su propia cuenta.", status_code=400)

    cuenta = (
        CuentaUsuario.objects.select_related("personal", "establecimiento")
        .filter(username=username_objetivo)
        .first()
    )
    if not cuenta:
        raise AuthServiceError("Cuenta no encontrada.", status_code=404)

    cuenta.activo = not cuenta.activo
    cuenta.save(update_fields=["activo"])
    return serializar_cuenta(cuenta)


def listar_cuentas_sistema() -> list[dict[str, Any]]:
    """Lista todas las cuentas ordenadas con administradores primero."""
    cuentas = CuentaUsuario.objects.select_related("personal", "establecimiento").order_by("rol", "username")
    return [serializar_cuenta(c) for c in cuentas]
