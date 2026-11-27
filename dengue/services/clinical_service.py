"""
Motor clínico de la Guía de Atención del Dengue (NTS N.° 211-MINSA/DGIESP-2024).
Toda la data fija de referencia (Anexo 12, Tabla 20, OMS IMC LMS, cortes de IMC,
criterios, comorbilidades, esquemas de hidratación, paracetamol y contraindicaciones)
se lee directamente desde las entidades de Django en la base de datos.
"""

from __future__ import annotations

import math
from datetime import date, datetime
from typing import Any

from django.utils import timezone


def _round_half_up(x: float) -> int:
    """Redondeo médico consistente con Math.round() del prototipo JS para valores >= 0."""
    return int(math.floor(x + 0.5))


def _r1(x: float) -> float:
    return round(x, 1)


def _fmt_es(x: float) -> str:
    val = str(int(x)) if round(x) == x else str(_r1(x))
    return val.replace(".", ",")


def _norm_cdf(z: float) -> float:
    """Aproximación Abramowitz & Stegun para CDF normal estándar (idéntica al HTML)."""
    t = 1.0 / (1.0 + 0.2316419 * abs(z))
    d = 0.3989423 * math.exp(-z * z / 2.0)
    p = d * t * (0.3193815 + t * (-0.3565638 + t * (1.781478 + t * (-1.821256 + t * 1.330274))))
    return 1.0 - p if z > 0 else p


def _parse_date(val: Any) -> date | None:
    if not val:
        return None
    if isinstance(val, date) and not isinstance(val, datetime):
        return val
    return datetime.strptime(str(val)[:10], "%Y-%m-%d").date()


def _to_float(val: Any) -> float | None:
    if val is None or val == "":
        return None
    try:
        f = float(val)
        return f if math.isfinite(f) else None
    except (TypeError, ValueError):
        return None


def cargar_catalogos_bd() -> dict[str, Any]:
    """Lee todas las tablas de data fija desde el ORM de Django."""
    from dengue.models import (
        CategoriaPoblacion,
        Comorbilidad,
        CorteClasificacionImc,
        CriterioClasificacion,
        CurvaReferenciaCurso,
        EsquemaHidratacion,
        FaseEnfermedad,
        GrupoClasificacion,
        IndicacionClinicaFija,
        MedicamentoContraindicado,
        PresentacionParacetamol,
        ReferenciaOmsImcLms,
        ReferenciaPresionAnexo12,
        ReferenciaPresionTabla20,
        ReglaPosologiaParacetamol,
    )

    fases = list(FaseEnfermedad.objects.order_by("orden").values())
    curva = list(CurvaReferenciaCurso.objects.order_by("dia").values())
    grupos = {g["codigo"]: g for g in GrupoClasificacion.objects.order_by("prioridad").values()}
    criterios = list(CriterioClasificacion.objects.filter(activo=True).order_by("grupo__prioridad", "orden").values())
    comorbilidades = list(Comorbilidad.objects.filter(activo=True).order_by("orden").values())
    poblaciones = {p["codigo"]: p for p in CategoriaPoblacion.objects.values()}

    esquemas = {}
    for esq in EsquemaHidratacion.objects.prefetch_related("pasos").all():
        esquemas[esq.codigo] = {
            "codigo": esq.codigo,
            "grupo_id": esq.grupo_id,
            "poblacion_id": esq.poblacion_id,
            "via": esq.via,
            "solucion_recomendada": esq.solucion_recomendada,
            "tope_volumen_24h_ml": esq.tope_volumen_24h_ml,
            "max_repeticiones_carga": esq.max_repeticiones_carga,
            "criterio_mejora": esq.criterio_mejora,
            "conducta_si_no_mejora": esq.conducta_si_no_mejora,
            "observaciones": esq.observaciones,
            "pasos": [
                {
                    "orden_paso": p.orden_paso,
                    "tipo_paso": p.tipo_paso,
                    "es_volumen_fijo": p.es_volumen_fijo,
                    "dosis_min": float(p.dosis_min) if p.dosis_min is not None else None,
                    "dosis_max": float(p.dosis_max) if p.dosis_max is not None else None,
                    "unidad_dosis": p.unidad_dosis,
                    "duracion_texto": p.duracion_texto,
                    "observacion": p.observacion,
                }
                for p in esq.pasos.order_by("orden_paso")
            ],
        }

    a12: dict[str, dict[str, dict[str, Any]]] = {"F": {}, "M": {}}
    for row in ReferenciaPresionAnexo12.objects.order_by("sexo", "orden").values():
        a12[row["sexo"]][row["codigo_edad"]] = {
            "etiqueta_edad": row["etiqueta_edad"],
            "pas_min": float(row["pas_min"]),
            "pad_min": float(row["pad_min"]),
            "pas_med": float(row["pas_med"]),
            "pad_med": float(row["pad_med"]),
            "pas_max": float(row["pas_max"]),
            "pad_max": float(row["pad_max"]),
            "pam_min": float(row["pam_min"]),
            "pam_med": float(row["pam_med"]),
            "pam_max": float(row["pam_max"]),
        }

    t20: dict[int, list[dict[str, Any]]] = {}
    for row in ReferenciaPresionTabla20.objects.order_by("edad_anios", "percentil_talla").values():
        t20.setdefault(row["edad_anios"], []).append(
            {
                "percentil_talla": row["percentil_talla"],
                "talla_cm": float(row["talla_cm"]),
                "pas": {
                    "50": float(row["pas_p50"]),
                    "90": float(row["pas_p90"]),
                    "95": float(row["pas_p95"]),
                    "q": float(row["pas_p95_mas_12"]),
                },
                "pad": {
                    "50": float(row["pad_p50"]),
                    "90": float(row["pad_p90"]),
                    "95": float(row["pad_p95"]),
                    "q": float(row["pad_p95_mas_12"]),
                },
            }
        )

    oms_lms: dict[str, list[dict[str, Any]]] = {"M": [], "F": []}
    for row in ReferenciaOmsImcLms.objects.order_by("sexo", "mes_edad").values():
        oms_lms[row["sexo"]].append(
            {
                "mes": row["mes_edad"],
                "L": float(row["param_l"]),
                "M": float(row["param_m"]),
                "S": float(row["param_s"]),
                "fuente": row["fuente_oms"],
            }
        )

    cortes_imc: dict[str, list[dict[str, Any]]] = {}
    for row in CorteClasificacionImc.objects.order_by("ambito", "orden").values():
        cortes_imc.setdefault(row["ambito"], []).append(
            {
                "codigo": row["codigo"],
                "categoria": row["categoria"],
                "valor_min": float(row["valor_min"]) if row["valor_min"] is not None else None,
                "valor_max": float(row["valor_max"]) if row["valor_max"] is not None else None,
                "severidad": row["severidad"],
                "usa_peso_ideal": row["usa_peso_ideal"],
                "es_factor_riesgo_b1": row["es_factor_riesgo_b1"],
            }
        )

    posologia = {p["codigo"]: p for p in ReglaPosologiaParacetamol.objects.values()}
    presentaciones = {p["codigo"]: p for p in PresentacionParacetamol.objects.order_by("orden").values()}
    contraindicaciones = list(MedicamentoContraindicado.objects.order_by("orden").values())
    indicaciones = list(IndicacionClinicaFija.objects.filter(activo=True).order_by("categoria", "orden").values())

    return {
        "fases": fases,
        "curva_referencia": curva,
        "grupos": grupos,
        "criterios": criterios,
        "comorbilidades": comorbilidades,
        "poblaciones": poblaciones,
        "esquemas": esquemas,
        "anexo12": a12,
        "tabla20": t20,
        "oms_lms": oms_lms,
        "cortes_imc": cortes_imc,
        "posologia_paracetamol": posologia,
        "presentaciones_paracetamol": presentaciones,
        "contraindicaciones": contraindicaciones,
        "indicaciones": indicaciones,
    }


def _clasificar_por_cortes(valor: float, lista_cortes: list[dict[str, Any]]) -> dict[str, Any]:
    for c in lista_cortes:
        vmin = c["valor_min"]
        vmax = c["valor_max"]
        if (vmin is None or valor >= vmin) and (vmax is None or valor <= vmax):
            return c
    return lista_cortes[-1]


def _buscar_anexo12(age_y: float, sexo: str, dias: float | None, anexo12: dict) -> tuple[str, dict[str, Any]]:
    tabla = anexo12["F" if sexo == "F" else "M"]
    if dias is not None and dias <= 7:
        return "<7 días", tabla["<7d"]
    if dias is not None and dias <= 30:
        return "8–30 días", tabla["8-30d"]
    meses = age_y * 12.0
    if meses < 6:
        return "1–5 meses", tabla["1-5m"]
    if meses < 12:
        return "6–11 meses", tabla["6-11m"]
    anio = min(int(math.floor(age_y)), 18)
    row = tabla[str(anio)]
    return row["etiqueta_edad"], row


def _evaluar_tabla20(age_y: float, talla: float | None, pas: float | None, pad: float | None, tabla20: dict) -> dict[str, Any] | None:
    if age_y < 1 or age_y >= 18 or not talla or pas is None or pad is None:
        return None
    anio = min(int(math.floor(age_y)), 17)
    filas = tabla20.get(anio)
    if not filas:
        return None
    elegida = filas[0]
    for fila in filas:
        if talla >= fila["talla_cm"]:
            elegida = fila

    def cat_pa(v: float, tipo: str) -> int:
        ref = elegida[tipo]
        if v >= ref["q"]:
            return 3
        if v >= ref["95"]:
            return 2
        if v >= ref["90"]:
            return 1
        return 0

    c = max(cat_pa(pas, "pas"), cat_pa(pad, "pad"))
    textos = [
        "Normal (menor de P90)",
        "Elevada (P90 a menor de P95)",
        "HTA estadio 1 (≥P95)",
        "HTA estadio 2 (≥P95+12)",
    ]
    return {
        "anio": anio,
        "percentil_talla": elegida["percentil_talla"],
        "categoria_num": c,
        "texto": textos[c],
        "p50": [elegida["pas"]["50"], elegida["pad"]["50"]],
        "p90": [elegida["pas"]["90"], elegida["pad"]["90"]],
        "p95": [elegida["pas"]["95"], elegida["pad"]["95"]],
        "p95_mas_12": [elegida["pas"]["q"], elegida["pad"]["q"]],
    }


def _evaluar_oms_imc(sexo: str, age_y: float, imc: float, oms_lms: dict, cortes: dict) -> dict[str, Any]:
    serie = oms_lms["F" if sexo == "F" else "M"]
    mo = min(max(age_y * 12.0, 0.0), 228.0)
    idx = int(math.floor(mo))
    frac = mo - idx
    a = serie[idx]
    b = serie[min(idx + 1, 228)]
    L = a["L"] + (b["L"] - a["L"]) * frac
    M = a["M"] + (b["M"] - a["M"]) * frac
    S = a["S"] + (b["S"] - a["S"]) * frac
    z = math.log(imc / M) / S if L == 0 else ((imc / M) ** L - 1.0) / (L * S)
    pct = _norm_cdf(z) * 100.0
    ambito = "MENOR_5" if age_y < 5 else "DE_5_A_19"
    corte = _clasificar_por_cortes(round(z, 2), cortes[ambito])
    return {
        "z": z,
        "pct": pct,
        "categoria": corte["categoria"],
        "severidad": corte["severidad"],
        "usa_peso_ideal": corte["usa_peso_ideal"],
        "ref": "Patrones OMS 2006 (0–5 años)" if age_y < 5 else "Referencia OMS 2007 (5–19 años)",
        "mediana": M,
    }


def holliday_segar(peso_kg: float) -> float:
    """Fórmula de mantenimiento Holliday-Segar en mL/h (Anexo 18)."""
    return 4.0 * min(peso_kg, 10.0) + 2.0 * min(max(peso_kg - 10.0, 0.0), 10.0) + 1.0 * max(peso_kg - 20.0, 0.0)


def evaluar_datos_paciente(payload: dict[str, Any], catalog: dict[str, Any] | None = None) -> dict[str, Any]:
    """Paso 1: Ejecuta todos los cálculos clínicos apoyándose en las tablas fijas de la BD."""
    cat = catalog or cargar_catalogos_bd()

    edad = _to_float(payload.get("edad"))
    peso = _to_float(payload.get("peso"))
    talla = _to_float(payload.get("talla"))
    fis = _parse_date(payload.get("fis"))
    if edad is None or peso is None or fis is None:
        raise ValueError("Debe completar edad, peso y fecha de inicio de fiebre.")

    unidad_edad = payload.get("edad_unidad", "a")
    age_y = edad / 12.0 if unidad_edad == "m" else (edad / 365.0 if unidad_edad == "d" else edad)
    sexo = "F" if payload.get("sexo", "F") == "F" else "M"
    gest = bool(payload.get("gestante")) and sexo == "F"
    fur = _parse_date(payload.get("fur"))
    peso_pre = _to_float(payload.get("peso_pre"))

    pas = _to_float(payload.get("pas"))
    pad = _to_float(payload.get("pad"))
    fc = _to_float(payload.get("fc"))
    fr = _to_float(payload.get("fr"))
    temp = _to_float(payload.get("temp"))
    llen = _to_float(payload.get("llen"))

    hoy = _parse_date(payload.get("fecha_evaluacion")) or timezone.localdate()
    dia = max(1, (hoy - fis).days + 1)
    nino = age_y < 18
    am = age_y > 65

    fase_obj = next(
        (
            f
            for f in cat["fases"]
            if dia >= f["dia_inicio_aprox"] and (f["dia_fin_aprox"] is None or dia <= f["dia_fin_aprox"])
        ),
        cat["fases"][-1],
    )

    pam = (pas + 2.0 * pad) / 3.0 if (pas is not None and pad is not None) else None
    pp = (pas - pad) if (pas is not None and pad is not None) else None

    imc = (peso / ((talla / 100.0) ** 2)) if talla else None
    imc_txt = ""
    who = None
    if imc is not None and not nino:
        imc_txt = _clasificar_por_cortes(round(imc, 2), cat["cortes_imc"]["ADULTO"])["categoria"]
    elif nino and imc is not None:
        who = _evaluar_oms_imc(sexo, age_y, imc, cat["oms_lms"], cat["cortes_imc"])
        imc_txt = who["categoria"]
    elif nino:
        imc_txt = "Ingrese la talla para valorar el peso (IMC para la edad, OMS)"

    ga = None
    imc_pre = None
    ganancia = None
    if gest:
        if fur:
            gd = (hoy - fur).days
            w = gd // 7
            ga = {
                "semanas": w,
                "dias": gd % 7,
                "trimestre": 1 if w < 14 else (2 if w < 28 else 3),
                "fuera_rango": gd < 0 or w > 44,
            }
        if peso_pre is not None:
            ganancia = peso - peso_pre
        if peso_pre is None:
            imc = None
            imc_txt = ""
        elif talla:
            imc_pre = peso_pre / ((talla / 100.0) ** 2)
            imc = imc_pre
            who = None
            imc_txt = _clasificar_por_cortes(round(imc_pre, 2), cat["cortes_imc"]["ADULTO"])["categoria"]
        else:
            imc = None
            imc_txt = "Ingrese la talla para el IMC pregestacional"

    hipot = False
    hta = False
    pres_est = ""
    pres_det = ""
    a12_info = None
    t20_info = None
    dias0 = edad if unidad_edad == "d" else None
    pulso_corto = pp is not None and pp <= 20

    if pam is not None:
        if not nino:
            hipot = pas < 90 or pad < 60 or pam < 70
            hta = pas >= 140 or pad >= 90
            pres_est = (
                "Hipotensión"
                if hipot
                else ("Presión elevada (posible HTA)" if hta else ("Pulso corto" if pulso_corto else "Sin hipotensión"))
            )
            pres_det = (
                "Adulto: hipotensión si PAS <90, PAD <60 o PAM <70 mmHg (NTS 5.1.21); "
                "presión elevada si PAS ≥140 o PAD ≥90 mmHg."
                + (" Si es hipertenso, marque HTA en comorbilidad: pasa a Grupo B1 y se usan los esquemas de adulto mayor o comorbilidad." if hta else "")
            )
        else:
            etq_a12, v = _buscar_anexo12(age_y, sexo, dias0, cat["anexo12"])
            a12_info = {"etiqueta": etq_a12, **v}
            pam_est = "bajo" if pam < v["pam_min"] else ("alto" if pam > v["pam_max"] else "normal")
            pas_min5 = (70 + 2 * int(math.floor(age_y))) if age_y <= 10 else None
            hipot = (pam < v["pam_min"]) or (pas_min5 is not None and pas < pas_min5)
            pres_est = "Hipotensión" if hipot else ("PAM sobre el máximo" if pam_est == "alto" else "PAM normal")
            pres_det = (
                f"Anexo 12 ({'mujeres' if sexo == 'F' else 'varones'}, {etq_a12}): "
                f"PAM mín {v['pam_min']} · media {v['pam_med']} · máx {v['pam_max']} mmHg; "
                f"PAS {v['pas_min']}–{v['pas_max']} y PAD {v['pad_min']}–{v['pad_max']}. "
                f"PAM del paciente: {_r1(pam)} ({pam_est})."
                + (f" PAS mínima esperada (P5, 70 + 2×edad): {pas_min5} mmHg." if pas_min5 is not None else "")
            )
            t20_info = _evaluar_tabla20(age_y, talla, pas, pad, cat["tabla20"])
            if not hipot and t20_info and t20_info["categoria_num"] >= 2:
                hta = True
                hta_lbl = "HTA estadio 1" if t20_info["categoria_num"] == 2 else "HTA estadio 2"
                pres_est = f"PA elevada (Tabla 20: {hta_lbl})"

    llen_lento = llen is not None and llen > 2
    choque_sug = bool(hipot or pulso_corto or llen_lento)

    peso_calc = peso
    peso_nota = "Peso real"
    if gest:
        if imc_pre is not None and imc_pre >= 25 and talla:
            pi = 45.5 + 0.91 * (talla - 152.4)
            rate = 0.22 if imc_pre >= 30 else 0.28
            gan = None
            gtxt = ""
            if ga and ga["semanas"] >= 0:
                if ga["semanas"] <= 13:
                    gan = 1.0
                    gtxt = "1.er trimestre: 1 kg"
                else:
                    gan = rate * ga["semanas"]
                    gtxt = f"{str(rate).replace('.', ',')} kg/semana × {ga['semanas']} semanas = {str(round(gan, 2)).replace('.', ',')} kg"
            peso_calc = round(pi + (gan or 0.0), 1)
            peso_nota = (
                f"Peso ideal de la gestante = peso ideal pregestacional ({str(_r1(pi)).replace('.', ',')} kg)"
                + (f" + ganancia de peso esperada ({gtxt})" if gan is not None else " (sin la fecha de última regla no se suma la ganancia de peso)")
                + " (material de hidratación en poblaciones especiales)"
            )
        elif imc_pre is not None:
            peso_nota = "Peso actual (IMC pregestacional menor de 25)"
        elif peso_pre is None:
            peso_nota = "Peso actual (sin peso pregestacional no se puede estimar el peso ideal; la norma indica individualizar los líquidos en la gestante)"
        else:
            peso_nota = "Peso actual (falta la talla para el peso ideal)"
    elif nino:
        if who and who["usa_peso_ideal"]:
            pin = None
            formula = ""
            if age_y < 1:
                if talla:
                    pin = (talla * talla * 1.65) / 1000.0
                    formula = "lactante: (talla² × 1,65) ÷ 1000"
            elif age_y < 7:
                pin = age_y * 2.0 + 8.0
                formula = "1–6 años (McLaren): (edad × 2) + 8"
            elif age_y < 13:
                pin = (age_y * 7.0 - 5.0) / 2.0
                formula = "7–12 años (McLaren): ((edad × 7) − 5) ÷ 2"
            elif talla:
                const_sex = 88 if sexo == "M" else 92
                pin = 0.9 * (talla - const_sex)
                formula = f"adolescente: 0,9 × (talla − {const_sex})"
            if pin is not None:
                peso_calc = round(pin, 1)
                peso_nota = f"Peso ideal del niño ({formula}) por {who['categoria'].lower()} (material de hidratación en poblaciones especiales)"
            else:
                peso_nota = "Peso real (falta la talla para estimar el peso ideal)"
    elif not nino and imc is not None and imc >= 25:
        if talla:
            pi = (45.5 if sexo == "F" else 50.0) + 0.91 * (talla - 152.4)
            peso_calc = round(pi, 1)
            peso_nota = "Peso ideal (sobrepeso u obesidad)"
        else:
            peso_nota = "Peso real (falta talla para el peso ideal)"

    pci = round(((45.5 if sexo == "F" else 50.0) + 0.91 * (talla - 152.4)), 1) if (not nino and talla) else None

    riesgos_auto = []
    if gest:
        riesgos_auto.append("Gestante")
    if age_y < 1:
        riesgos_auto.append("Menor de 1 año")
    if age_y > 65:
        riesgos_auto.append("Mayor de 65 años")
    if not nino and imc is not None and imc >= 40:
        riesgos_auto.append("Obesidad mórbida (IMC ≥40)")

    return {
        "edad": edad,
        "edad_unidad": unidad_edad,
        "age_y": round(age_y, 4),
        "peso": peso,
        "talla": talla,
        "sexo": sexo,
        "gest": gest,
        "nino": nino,
        "am": am,
        "fis": fis.isoformat(),
        "dia": dia,
        "fase": fase_obj["nombre"],
        "fase_codigo": fase_obj["codigo"],
        "pam": _r1(pam) if pam is not None else None,
        "pp": _r1(pp) if pp is not None else None,
        "imc": _r1(imc) if imc is not None else None,
        "imc_txt": imc_txt,
        "imc_pre": _r1(imc_pre) if imc_pre is not None else None,
        "ganancia": _r1(ganancia) if ganancia is not None else None,
        "peso_pre": peso_pre,
        "ga": ga,
        "who": who,
        "a12": a12_info,
        "t20": t20_info,
        "hipot": hipot,
        "hta": hta,
        "pulso_corto": pulso_corto,
        "llen_lento": llen_lento,
        "choque_sug": choque_sug,
        "pres_est": pres_est,
        "pres_det": pres_det,
        "peso_calc": peso_calc,
        "peso_nota": peso_nota,
        "pci": pci,
        "pas": pas,
        "pad": pad,
        "fc": fc,
        "fr": fr,
        "temp": temp,
        "llen": llen,
        "riesgos_auto": riesgos_auto,
        "alerta_fase_critica": 3 <= dia <= 7,
    }


def clasificar_caso(calculos: dict[str, Any], payload: dict[str, Any], catalog: dict[str, Any] | None = None) -> dict[str, Any]:
    """Paso 2: Clasifica el caso en Grupo A, B1, B2 o C usando los catálogos de la BD."""
    cat = catalog or cargar_catalogos_bd()
    know = payload.get("know", "si")
    comorb_sel = [k for k, v in (payload.get("comorb") or {}).items() if v] if isinstance(payload.get("comorb"), dict) else list(payload.get("comorb") or [])
    comorb_map = {c["codigo"]: c for c in cat["comorbilidades"]}
    comorb_nombres = [comorb_map[k]["nombre"] for k in comorb_sel if k in comorb_map]

    if know == "si":
        grupo_cod = payload.get("grupo_sel", "")
        if grupo_cod not in cat["grupos"]:
            raise ValueError("Debe seleccionar un grupo de clasificación válido (A, B1, B2 o C).")
        grupo = cat["grupos"][grupo_cod]
        return {
            "grupo": grupo_cod,
            "grupo_nombre": grupo["nombre"],
            "why": "Seleccionado por el médico",
            "comorbilidades": [k for k in comorb_sel if k in comorb_map],
            "comorbilidades_nombres": comorb_nombres,
            "alerta_choque_discrepante": bool(calculos.get("choque_sug") and grupo_cod != "C"),
            "lugar_atencion": grupo["lugar_atencion"],
            "tiempo_atencion": grupo["tiempo_atencion"],
        }

    crit_map = {c["codigo"]: c for c in cat["criterios"]}
    grave_sel = [k for k, v in (payload.get("grave") or {}).items() if v] if isinstance(payload.get("grave"), dict) else list(payload.get("grave") or [])
    alarma_sel = [k for k, v in (payload.get("alarma") or {}).items() if v] if isinstance(payload.get("alarma"), dict) else list(payload.get("alarma") or [])
    riesgo_sel = [k for k, v in (payload.get("riesgo") or {}).items() if v] if isinstance(payload.get("riesgo"), dict) else list(payload.get("riesgo") or [])

    if grave_sel:
        g_cod = "C"
        etiquetas = [crit_map[k]["etiqueta_corta"] for k in grave_sel if k in crit_map]
        why = "Signo de gravedad: " + ", ".join(etiquetas)
    elif alarma_sel:
        g_cod = "B2"
        etiquetas = [crit_map[k]["etiqueta_corta"].lower() for k in alarma_sel if k in crit_map]
        why = "Signo de alarma: " + ", ".join(etiquetas)
    else:
        riesgos_etq = [crit_map[k]["etiqueta_corta"].lower() for k in riesgo_sel if k in crit_map]
        todos_riesgos = list(calculos.get("riesgos_auto") or []) + comorb_nombres + riesgos_etq
        if todos_riesgos:
            g_cod = "B1"
            why = "Factor de riesgo: " + ", ".join(todos_riesgos)
        else:
            g_cod = "A"
            why = "Sin signos de gravedad ni de alarma, sin factores de riesgo"

    grupo = cat["grupos"][g_cod]
    return {
        "grupo": g_cod,
        "grupo_nombre": grupo["nombre"],
        "why": why,
        "comorbilidades": [k for k in comorb_sel if k in comorb_map],
        "comorbilidades_nombres": comorb_nombres,
        "alerta_choque_discrepante": bool(calculos.get("choque_sug") and g_cod != "C"),
        "lugar_atencion": grupo["lugar_atencion"],
        "tiempo_atencion": grupo["tiempo_atencion"],
    }


def _gtt(mlh: float, nino: bool) -> int:
    return _round_half_up(mlh) if nino else _round_half_up(mlh / 3.0)


def generar_plan_manejo(
    calculos: dict[str, Any],
    clasificacion: dict[str, Any],
    presentacion_codigo: str = "24",
    catalog: dict[str, Any] | None = None,
) -> dict[str, Any]:
    """Paso 3: Calcula los volúmenes, goteos, paracetamol e indicaciones desde los esquemas de la BD."""
    cat = catalog or cargar_catalogos_bd()
    g = clasificacion["grupo"]
    comorbs = set(clasificacion.get("comorbilidades") or [])
    nino = bool(calculos["nino"])
    gest = bool(calculos["gest"])
    am = bool(calculos["am"])
    peso_real = float(calculos["peso"])
    peso_calc = float(calculos["peso_calc"])

    if gest:
        pk = "GEST"
    elif nino:
        pk = "NINO"
    elif am or len(comorbs) > 0:
        pk = "AM"
    else:
        pk = "ADU"

    # En B2, el esquema de gestante sigue la misma tabla de adulto (B2_ADU) según HTML/flujograma
    esq_key = f"{g}_{'ADU' if (g == 'B2' and pk == 'GEST') else pk}"
    if g == "A" and pk in ("GEST", "AM"):
        esq_key = "A_ADU"

    esquema = cat["esquemas"].get(esq_key)
    pob = cat["poblaciones"][pk]

    filas_esquema = []
    if esquema:
        for paso in esquema["pasos"]:
            dmin = paso["dosis_min"]
            dmax = paso["dosis_max"]
            if paso["tipo_paso"] == "BOLO":
                vol = dmin if paso["es_volumen_fijo"] else dmin * peso_calc
                filas_esquema.append(
                    {
                        "paso": "Bolo (reto)",
                        "ritmo": f"{int(dmin)} mL" if paso["es_volumen_fijo"] else f"{_fmt_es(dmin)} mL/kg",
                        "ml_hora_o_total": f"{_round_half_up(vol)} mL en total",
                        "gotas_min": "—",
                        "duracion": paso["duracion_texto"],
                    }
                )
            elif dmin is not None and dmax is not None:
                lo = dmin * peso_calc
                hi = dmax * peso_calc
                rng = f"{_fmt_es(dmin)} {paso['unidad_dosis']}" if dmin == dmax else f"{_fmt_es(dmin)}–{_fmt_es(dmax)} {paso['unidad_dosis']}"
                ml_txt = str(_round_half_up(lo)) if dmin == dmax else f"{_round_half_up(lo)}–{_round_half_up(hi)}"
                gtt_txt = str(_gtt(lo, nino)) if dmin == dmax else f"{_gtt(lo, nino)}–{_gtt(hi, nino)}"
                filas_esquema.append(
                    {
                        "paso": paso["orden_paso"],
                        "ritmo": rng,
                        "ml_hora_o_total": ml_txt,
                        "gotas_min": gtt_txt,
                        "duracion": paso["duracion_texto"],
                    }
                )

    holliday_24h = _round_half_up(holliday_segar(peso_calc) * 24.0) if (g == "A" and nino) else None

    # Paracetamol
    regla_para = cat["posologia_paracetamol"]["NINO" if nino else "ADULTO"]
    pres_obj = cat["presentaciones_paracetamol"].get(presentacion_codigo) or cat["presentaciones_paracetamol"]["24"]
    if nino:
        lo_mg = 10.0 * peso_real
        hi_mg = 15.0 * peso_real
        max_dia = 75.0 * peso_real
        if pres_obj["codigo"] == "500x":
            pres_txt = "Tableta 500 mg: no permite ajustar bien la dosis por peso; use otra presentación si el niño pesa menos de 33 kg."
        elif pres_obj["codigo"] == "100":
            mg_gota = float(pres_obj["mg_por_gota"] or 5.0)
            pres_txt = f"Dosis de {_round_half_up(lo_mg / mg_gota)}–{_round_half_up(hi_mg / mg_gota)} gotas por toma ({_round_half_up(lo_mg)}–{_round_half_up(hi_mg)} mg), cada 6 h. Se asume 1 gota = 5 mg (20 gotas = 1 mL); verifique la equivalencia en el frasco."
        else:
            mg_ml = float(pres_obj["concentracion_mg_por_ml"] or 24.0)
            pres_txt = f"Dosis de {_fmt_es(_r1(lo_mg / mg_ml))}–{_fmt_es(_r1(hi_mg / mg_ml))} mL por toma ({_round_half_up(lo_mg)}–{_round_half_up(hi_mg)} mg), cada 6 h."
        paracetamol_info = {
            "dosis_texto": f"{_round_half_up(lo_mg)}–{_round_half_up(hi_mg)} mg por dosis",
            "frecuencia": regla_para["intervalo_horas_texto"],
            "max_24h_texto": f"máximo 5 dosis en 24 h y {_round_half_up(max_dia)} mg/día (75 mg/kg/día)",
            "presentacion_codigo": pres_obj["codigo"],
            "presentacion_texto": pres_txt,
        }
    else:
        paracetamol_info = {
            "dosis_texto": "500–1000 mg por dosis",
            "frecuencia": regla_para["intervalo_horas_texto"],
            "max_24h_texto": "máximo 4 g al día",
            "presentacion_codigo": None,
            "presentacion_texto": None,
        }

    precauciones = [c for c in ("hep", "erc") if c in comorbs]
    contraindicados = [
        c
        for c in cat["contraindicaciones"]
        if c["aplica_todos_grupos"] or c["solo_grupo_especifico_id"] == g
    ]
    indicaciones = [
        i
        for i in cat["indicaciones"]
        if i["grupo_aplica_id"] is None or i["grupo_aplica_id"] == g
    ]

    return {
        "grupo": g,
        "grupo_nombre": clasificacion["grupo_nombre"],
        "poblacion_codigo": pk,
        "poblacion_nombre": pob["nombre"],
        "unidad_goteo": "microgotas/min (60 gtt/mL)" if nino else "gotas/min (macrogoteo 20 gtt/mL)",
        "peso_real": peso_real,
        "peso_calc": peso_calc,
        "esquema": esquema,
        "filas_esquema": filas_esquema,
        "holliday_24h_ml": holliday_24h,
        "paracetamol": paracetamol_info,
        "precaucion_hep": "hep" in precauciones,
        "precaucion_erc": "erc" in precauciones,
        "contraindicados": contraindicados,
        "indicaciones": indicaciones,
        "alerta_gestante_comorb_c": bool(g == "C" and pk == "GEST" and len(comorbs) > 0),
    }


def evaluar_flujo_urinario(diuresis_ml: float, horas: float, peso_real_kg: float) -> dict[str, Any]:
    """Calcula el flujo urinario en Grupo C tras cada reto (meta 1 a 3 mL/kg/h)."""
    if diuresis_ml < 0 or horas <= 0 or peso_real_kg <= 0:
        raise ValueError("Ingrese valores válidos de diuresis (>=0), horas (>0) y peso (>0).")
    flujo = diuresis_ml / peso_real_kg / horas
    if flujo < 1.0:
        estado = "bajo"
        mensaje = "Por debajo de 1: puede haber hipoperfusión o hipovolemia; reevalúe."
    elif flujo > 3.0:
        estado = "alto"
        mensaje = "Por encima de 3: valore reducir el ritmo de líquidos y vigile sobrecarga."
    else:
        estado = "normal"
        mensaje = "Dentro de 1–3 mL/kg/h."
    return {
        "flujo_ml_kg_h": round(flujo, 1),
        "estado": estado,
        "mensaje": mensaje,
    }
