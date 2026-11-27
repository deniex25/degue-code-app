"""
Script de creación de esquema y carga de DATA FIJA + credenciales HISMINSA
para ejecutar sobre Django Entities (models.py) — Dengue NTS N.° 211-MINSA/DGIESP-2024.

Modos de ejecución:
  1. Standalone (sin proyecto Django externo; usa SQLite local o la BD configurada):
       python seed_dengue_nts211.py --estrategia DNI
  2. Dentro de un proyecto Django existente (recomendado en producción):
       DJANGO_SETTINGS_MODULE=mi_proyecto.settings python seed_dengue_nts211.py --app-label dengue --estrategia DNI
     O desde manage.py shell:
       from seed_dengue_nts211 import ejecutar_todo
       ejecutar_todo(estrategia_usuario="DNI")

Opciones de estrategia para `username` (usando `Codigo_Unico` como contraseña inicial):
  - DNI          (Recomendada): username = Numero_Documento (DNI del personal HISMINSA)
  - COMPUESTO                 : username = "<Codigo_Unico>_<Numero_Documento>" (si rota en varias IPRESS)
  - CODIGO_UNICO              : username = Codigo_Unico (cuenta institucional única por establecimiento)
  - COLEGIATURA               : username = Numero_Colegiatura (CMP/CEP)
"""

from __future__ import annotations

import argparse
import importlib.util
import os
import sys
import types
from decimal import Decimal
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent


def inicializar_django(app_label: str | None = None):
    """
    Inicializa Django. Si DJANGO_SETTINGS_MODULE ya está definido, usa el proyecto
    existente; en caso contrario configura Django en modo standalone con SQLite.
    Retorna el módulo `models` cargado bajo el `app_label` activo.
    """
    import django
    from django.conf import settings

    if not os.environ.get("DJANGO_SETTINGS_MODULE") and not settings.configured:
        pkg_name = app_label or "dengue_nts211"
        db_path = BASE_DIR / "dengue_nts211.sqlite3"
        settings.configure(
            DEBUG=False,
            SECRET_KEY="seed-dengue-nts211-schema-loader",
            DATABASES={
                "default": {
                    "ENGINE": "django.db.backends.sqlite3",
                    "NAME": str(db_path),
                }
            },
            INSTALLED_APPS=[
                "django.contrib.auth",
                "django.contrib.contenttypes",
                pkg_name,
            ],
            TIME_ZONE="America/Lima",
            USE_TZ=True,
            DEFAULT_AUTO_FIELD="django.db.models.BigAutoField",
        )
        # Registrar paquete virtual en memoria para que models.py pertenezca a INSTALLED_APPS
        if pkg_name not in sys.modules:
            pkg = types.ModuleType(pkg_name)
            pkg.__path__ = [str(BASE_DIR)]
            sys.modules[pkg_name] = pkg
        django.setup()
        models_name = f"{pkg_name}.models"
        if models_name not in sys.modules:
            spec = importlib.util.spec_from_file_location(models_name, str(BASE_DIR / "models.py"))
            mod = importlib.util.module_from_spec(spec)
            sys.modules[models_name] = mod
            spec.loader.exec_module(mod)
        return sys.modules[models_name]

    django.setup()
    if app_label:
        return importlib.import_module(f"{app_label}.models")
    if str(BASE_DIR) not in sys.path:
        sys.path.insert(0, str(BASE_DIR))
    import models as mod
    return mod


# ==============================================================================
# DATA FIJA EXACTA EXTRAÍDA DE HTML, FLUJOGRAMA Y NTS N.° 211-MINSA/DGIESP-2024
# ==============================================================================

ADMIN_SEED = {
    "username": "admin",
    "password_prueba": "admin123",
    "salt": 'a7c91e04b2d85f36',
    "hash_sha256": 'bd1dc1017d8278c913c63e7346fd6598045c778d6df7389e8a88c4b57f9e1e4b',
}

FASES_DATA = [('FEBRIL', 'Febril', 1, 3, '2 a 7 días (aprox. días 1–3)', 'Deshidratación', 'Al final de esta fase, al caer la fiebre, pueden aparecer los signos de alarma.', 1), ('CRITICA', 'Crítica', 4, 6, '24 a 48 horas al caer la fiebre (aprox. días 4–6)', 'Choque, sangrado y daño de órganos por fuga plasmática', 'Empieza al caer la fiebre: vigilar signos de alarma y diuresis horaria.', 2), ('RECUPERACION', 'Recuperación', 7, None, '48 a 72 horas (aprox. desde día 7)', 'Sobrecarga de líquidos', 'Mejoran los síntomas y la diuresis; vigilar sobrecarga hídrica.', 3)]

CURVA_REF_DATA = [(1, 'FEBRIL', 39.0, 0.78), (2, 'FEBRIL', 39.5, 0.7), (3, 'FEBRIL', 39.6, 0.6), (4, 'CRITICA', 38.6, 0.46), (5, 'CRITICA', 37.6, 0.34), (6, 'CRITICA', 37.2, 0.3), (7, 'RECUPERACION', 37.1, 0.36), (8, 'RECUPERACION', 37.1, 0.5), (9, 'RECUPERACION', 37.1, 0.62), (10, 'RECUPERACION', 37.1, 0.74)]

GRUPOS_DATA = [('C', 'Grupo C · Dengue grave', 1, 'P1', 'Choque · dificultad respiratoria · sangrado grave · daño de órgano.', 'Urgencia y referencia a UCI', 'Inmediata', True, True, '#F7C6CB', '#B4232F'), ('B2', 'Grupo B2 · Con signos de alarma', 2, 'P2', 'Dolor abdominal intenso · vómitos persistentes · sangrado de mucosas o piel · letargia · derrame seroso · lipotimia · hepatomegalia >2 cm · hematocrito en aumento. Basta con uno.', 'Hospital o unidad de vigilancia clínica de dengue', 'Menos de 30 min', True, False, '#FAD6B8', '#B45309'), ('B1', 'Grupo B1 · Sin alarma, con riesgo', 3, 'P3', 'Gestante, <1 año o >65 años · obesidad mórbida · comorbilidad · riesgo social · no tolera la vía oral u orina menos de 1 vez cada 6 h. Basta con uno.', 'Observación u hospitalización (UVICLIN o EESS)', '30–60 min', True, False, '#FBEDA8', '#8A6D00'), ('A', 'Grupo A · Sin alarma, sin riesgo', 4, 'NINGUNA', 'Tolera la vía oral · orina al menos 1 vez cada 6 h · sin signos de alarma · sin comorbilidad ni riesgo social.', 'Hogar, con control cada 24 h', '—', False, False, '#C9E7C0', '#2F7D32')]

CRITERIOS_DATA = [('choque', 'C', 'GRAVE', 'Choque', 'Choque: pulso débil, llenado capilar >2 s, frialdad, PA baja o presión de pulso ≤20', False, 1), ('sdr', 'C', 'GRAVE', 'Dificultad respiratoria por fuga de plasma', 'Dificultad respiratoria por fuga de plasma', False, 2), ('sang', 'C', 'GRAVE', 'Sangrado grave', 'Sangrado grave', False, 3), ('organo', 'C', 'GRAVE', 'Daño de órgano', 'Daño de órgano: TGO/TGP ≥1000, Glasgow <15, convulsiones, miocarditis', False, 4), ('dolor', 'B2', 'ALARMA', 'Dolor abdominal intenso y continuo', 'Dolor abdominal intenso y continuo', False, 1), ('vom', 'B2', 'ALARMA', 'Vómitos persistentes', 'Vómitos persistentes', False, 2), ('mucosa', 'B2', 'ALARMA', 'Sangrado de mucosas o piel', 'Sangrado de mucosas o piel', False, 3), ('letargia', 'B2', 'ALARMA', 'Letargia o irritabilidad', 'Letargia o irritabilidad', False, 4), ('derrame', 'B2', 'ALARMA', 'Derrame seroso (ascitis, pleural)', 'Derrame seroso (ascitis, pleural)', False, 5), ('lipo', 'B2', 'ALARMA', 'Lipotimia', 'Lipotimia', False, 6), ('hepato', 'B2', 'ALARMA', 'Hepatomegalia >2 cm', 'Hepatomegalia >2 cm', False, 7), ('hto', 'B2', 'ALARMA', 'Hematocrito en aumento progresivo', 'Hematocrito en aumento progresivo', False, 8), ('social', 'B1', 'RIESGO_CLINICO', 'Riesgo social', 'Riesgo social: vive solo, lejos o sin transporte', False, 1), ('novo', 'B1', 'RIESGO_CLINICO', 'No tolera la vía oral', 'No tolera la vía oral', False, 2), ('oliguria', 'B1', 'RIESGO_CLINICO', 'Orina menos de 1 vez cada 6 h', 'Orina menos de 1 vez cada 6 h', False, 3), ('gestante', 'B1', 'RIESGO_AUTOMATICO', 'Gestante', 'Paciente mujer gestante (detectado en datos del paso 1).', True, 10), ('menor_1a', 'B1', 'RIESGO_AUTOMATICO', 'Menor de 1 año', 'Edad menor a 1 año (detectado en datos del paso 1).', True, 11), ('mayor_65a', 'B1', 'RIESGO_AUTOMATICO', 'Mayor de 65 años', 'Adulto mayor >65 años (detectado en datos del paso 1).', True, 12), ('obesidad_morbida', 'B1', 'RIESGO_AUTOMATICO', 'Obesidad mórbida (IMC ≥40)', 'Adulto con IMC >= 40 kg/m² (detectado en datos del paso 1).', True, 13)]

COMORB_DATA = [('hta', 'Hipertensión arterial', 'B1', True, False, 1), ('dm', 'Diabetes', 'B1', True, False, 2), ('asma', 'Asma', 'B1', True, False, 3), ('erc', 'Enfermedad renal crónica', 'B1', True, True, 4), ('hep', 'Hepatopatía', 'B1', True, True, 5), ('gas', 'Gastritis o úlcera', 'B1', True, False, 6), ('acoag', 'Uso de anticoagulantes', 'B1', True, False, 7), ('otra', 'Otra comorbilidad relevante', 'B1', True, False, 8)]

POBLACIONES_DATA = [('ADU', 'Adulto', 'Edad >= 18 y <= 65 años, no gestante, sin comorbilidad', 'macrogoteo', 20, 1.0, 3.0, 'Hombre: 50 + 0.91 × (talla - 152.4); Mujer: 45.5 + 0.91 × (talla - 152.4)'), ('NINO', 'Niño', 'Edad < 18 años', 'microgoteo', 60, 1.5, 2.0, 'Lactante: (talla²×1.65)/1000; 1-6a: (edad×2)+8; 7-12a: ((edad×7)-5)/2; >12a: 0.9×(talla-88 V / -92 M)'), ('GEST', 'Gestante', 'Paciente mujer gestante', 'macrogoteo', 20, 1.0, 3.0, 'Si IMC pregestacional >= 25: ideal pregestacional + ganancia esperada (1kg 1er trim; luego 0.28 o 0.22 kg/sem)'), ('AM', 'Adulto mayor o con comorbilidad', 'Edad > 65 años o adulto con al menos una comorbilidad', 'macrogoteo', 20, 1.0, 3.0, 'Igual que adulto si IMC >= 25 (peso ideal)')]

ESQUEMAS_DATA = [('A_ADU', 'A', 'ADU', 'ORAL', 'Agua, suero oral, jugos, sopas', None, None, 'Control cada 24 h hasta 24–48 h tras caer la fiebre.', 'Si aparece algún signo de alarma, acudir de inmediato (se maneja como Grupo B2).', 'Mínimo 2 litros al día.'), ('A_NINO', 'A', 'NINO', 'ORAL', 'Suero oral, líquidos orales, lactancia materna en lactante', None, None, 'Control cada 24 h hasta 24–48 h tras caer la fiebre.', 'Si aparece algún signo de alarma, acudir de inmediato (se maneja como Grupo B2).', 'Calcular volumen mínimo diario con fórmula Holliday-Segar (4-2-1 mL/kg/h × 24 h).'), ('B1_ADU', 'B1', 'ADU', 'IV', 'Lactato de Ringer o suero salino 0.9 %', None, None, 'En cuanto tolere la vía oral, retirar vía IV y continuar líquidos orales.', 'Si aparece un signo de alarma, pasar a Grupo B2.', 'Vía oral abundante; IV de mantenimiento solo si no bebe, bebe poco o está deshidratado.'), ('B1_NINO', 'B1', 'NINO', 'IV', 'Lactato de Ringer o suero salino 0.9 %', None, None, 'Reevaluar cada hora; al tolerar vía oral retirar vía IV.', 'Si aparece un signo de alarma, pasar a Grupo B2.', 'Mantenimiento IV 2–3 mL/kg/h.'), ('B1_GEST', 'B1', 'GEST', 'IV', 'Lactato de Ringer o suero salino 0.9 %', None, None, 'Monitoreo cada hora y vigilancia fetal.', 'Si aparece un signo de alarma, pasar a Grupo B2.', 'Dosis individualizada, manejo conjunto con Ginecología.'), ('B1_AM', 'B1', 'AM', 'IV', 'Lactato de Ringer o suero salino 0.9 %', 2000, None, 'Monitoreo cada hora.', 'Si aparece un signo de alarma, pasar a Grupo B2.', 'Máximo 2000 mL en 24 h (≈83 mL/h); referencia 2–4 mL/kg/h sin superar el tope.'), ('B2_ADU', 'B2', 'ADU', 'IV', 'Lactato de Ringer o suero salino 0.9 %', None, 3, 'Desaparecen signos de alarma y diuresis >= 1 mL/kg/h: bajar ritmo cada 2–4 h hasta mantenimiento.', 'Repetir carga inicial (máximo 3 cargas); si persiste, manejar como Grupo C.', 'Hospitalizar; hidratación IV inmediata (<30 min).'), ('B2_NINO', 'B2', 'NINO', 'IV', 'Lactato de Ringer o suero salino 0.9 %', None, 3, 'Desaparecen signos de alarma y diuresis 1.5–2 mL/kg/h: bajar ritmo cada 2–4 h.', 'Repetir carga inicial (máximo 3 cargas); si persiste, manejar como Grupo C.', 'Hospitalizar; hidratación IV inmediata (<30 min).'), ('B2_AM', 'B2', 'AM', 'IV', 'Lactato de Ringer o suero salino 0.9 %', None, 3, 'Desaparecen signos de alarma y diuresis >= 1 mL/kg/h: bajar ritmo progresivamente.', 'Repetir carga inicial (máximo 3 cargas); si persiste, manejar como Grupo C.', 'Monitoreo clínico cada hora y balance hídrico.'), ('C_ADU', 'C', 'ADU', 'IV', 'Lactato de Ringer o suero salino 0.9 %', None, 3, 'Desaparecen signos de choque y diuresis >= 1 mL/kg/h: bajar ritmo según tabla.', 'Repetir bolo (2.º y 3.er), descartar sangrado oculto, sobrecarga o infección, considerar inotrópico.', 'Urgencia UCI; 2 vías venosas, O2, sonda vesical, flujo urinario meta 1–3 mL/kg/h.'), ('C_NINO', 'C', 'NINO', 'IV', 'Lactato de Ringer o suero salino 0.9 %', None, 3, 'Desaparecen signos de choque y diuresis 1.5–2 mL/kg/h: bajar ritmo según tabla.', 'Repetir bolo (2.º y 3.er), descartar sangrado oculto y considerar inotrópico.', 'Urgencia UCI; 2 vías venosas, O2, sonda vesical.'), ('C_GEST', 'C', 'GEST', 'IV', 'Lactato de Ringer o suero salino 0.9 %', None, 3, 'Desaparecen signos de choque y diuresis >= 1 mL/kg/h: bajar ritmo según tabla.', 'Repetir bolo; si tiene comorbilidad usar reto de 250 mL en 15–30 min c/15 min.', 'Manejo con Ginecología y vigilancia fetal.'), ('C_AM', 'C', 'AM', 'IV', 'Lactato de Ringer o suero salino 0.9 %', None, 3, 'Si mejora: 5, 4, 3 y 2 mL/kg/h con monitoreo cada hora.', 'Repetir reto de 250 mL en 15–30 min (hasta 3 veces) si choque persiste y no hay sobrecarga; valorar inotrópicos.', 'Reto fijo de 250 mL.')]

PASOS_DATA = [('A_ADU', 1, 'ORAL', True, 2000.0, None, 'mL/día', '24 h', 'Mínimo 2 litros diarios por vía oral.'), ('A_NINO', 1, 'ORAL', False, None, None, 'Holliday-Segar', '24 h', '4 mL/kg/h primeros 10 kg + 2 mL/kg/h siguientes 10 kg + 1 mL/kg/h adicional.'), ('B1_ADU', 1, 'MANTENIMIENTO', False, 2.0, 4.0, 'mL/kg/h', '24 h', 'Solo si no tolera o no bebe suficiente vía oral.'), ('B1_NINO', 1, 'MANTENIMIENTO', False, 2.0, 3.0, 'mL/kg/h', '24 h', 'Solo si no bebe o está deshidratado.'), ('B1_GEST', 1, 'MANTENIMIENTO', False, None, None, 'Individualizada', 'Según Ginecología', 'Dosis individualizada con Ginecología.'), ('B1_AM', 1, 'MANTENIMIENTO', False, 2.0, 4.0, 'mL/kg/h', '24 h', 'No superar tope de 2000 mL en 24 h (≈83 mL/h).'), ('B2_ADU', 1, 'CARGA', False, 10.0, 10.0, 'mL/kg/h', '1 h (carga inicial)', 'Carga inicial'), ('B2_ADU', 2, 'REDUCCION', False, 5.0, 7.0, 'mL/kg/h', '2–4 h', 'Reducción progresiva'), ('B2_ADU', 3, 'REDUCCION', False, 3.0, 5.0, 'mL/kg/h', '2–4 h', 'Reducción progresiva'), ('B2_ADU', 4, 'REDUCCION', False, 2.0, 4.0, 'mL/kg/h', '24 h', 'Reducción progresiva'), ('B2_NINO', 1, 'CARGA', False, 5.0, 7.0, 'mL/kg/h', '1 h (carga inicial)', 'Carga inicial'), ('B2_NINO', 2, 'REDUCCION', False, 3.0, 5.0, 'mL/kg/h', '2–4 h', 'Reducción progresiva'), ('B2_NINO', 3, 'REDUCCION', False, 2.0, 3.0, 'mL/kg/h', '2–4 h', 'Reducción progresiva'), ('B2_NINO', 4, 'REDUCCION', False, 2.0, 3.0, 'mL/kg/h', '24–48 h', 'Reducción progresiva'), ('B2_AM', 1, 'CARGA', False, 5.0, 5.0, 'mL/kg/h', '1 h (carga inicial)', 'Carga inicial'), ('B2_AM', 2, 'REDUCCION', False, 4.0, 4.0, 'mL/kg/h', '2–4 h', 'Reducción progresiva'), ('B2_AM', 3, 'REDUCCION', False, 3.0, 3.0, 'mL/kg/h', '2–4 h', 'Reducción progresiva'), ('B2_AM', 4, 'REDUCCION', False, 2.0, 2.0, 'mL/kg/h', '24–48 h', 'Reducción progresiva'), ('C_ADU', 1, 'BOLO', False, 20.0, 20.0, 'mL/kg', '15–30 min', 'Bolo / reto inicial'), ('C_ADU', 2, 'REDUCCION', False, 10.0, 10.0, 'mL/kg/h', '1–2 h', 'Reducción progresiva'), ('C_ADU', 3, 'REDUCCION', False, 5.0, 7.0, 'mL/kg/h', '2–4 h', 'Reducción progresiva'), ('C_ADU', 4, 'REDUCCION', False, 3.0, 5.0, 'mL/kg/h', '2–4 h', 'Reducción progresiva'), ('C_ADU', 5, 'REDUCCION', False, 2.0, 4.0, 'mL/kg/h', '24–48 h', 'Reducción progresiva'), ('C_NINO', 1, 'BOLO', False, 20.0, 20.0, 'mL/kg', '15–30 min', 'Bolo / reto inicial'), ('C_NINO', 2, 'REDUCCION', False, 10.0, 10.0, 'mL/kg/h', '1 h', 'Reducción progresiva'), ('C_NINO', 3, 'REDUCCION', False, 5.0, 7.0, 'mL/kg/h', '1–2 h', 'Reducción progresiva'), ('C_NINO', 4, 'REDUCCION', False, 3.0, 5.0, 'mL/kg/h', '2–4 h', 'Reducción progresiva'), ('C_NINO', 5, 'REDUCCION', False, 2.0, 3.0, 'mL/kg/h', '24–48 h', 'Reducción progresiva'), ('C_GEST', 1, 'BOLO', False, 10.0, 10.0, 'mL/kg', '15–30 min', 'Bolo / reto inicial'), ('C_GEST', 2, 'REDUCCION', False, 10.0, 10.0, 'mL/kg/h', '1–2 h', 'Reducción progresiva'), ('C_GEST', 3, 'REDUCCION', False, 5.0, 7.0, 'mL/kg/h', '4–6 h', 'Reducción progresiva'), ('C_GEST', 4, 'REDUCCION', False, 3.0, 5.0, 'mL/kg/h', '2–4 h', 'Reducción progresiva'), ('C_GEST', 5, 'REDUCCION', False, 2.0, 4.0, 'mL/kg/h', '24–48 h', 'Reducción progresiva'), ('C_AM', 1, 'BOLO', True, 250.0, 250.0, 'mL', '15–30 min', 'Bolo / reto inicial'), ('C_AM', 2, 'REDUCCION', False, 5.0, 5.0, 'mL/kg/h', '1–2 h', 'Reducción progresiva'), ('C_AM', 3, 'REDUCCION', False, 4.0, 4.0, 'mL/kg/h', '4–6 h', 'Reducción progresiva'), ('C_AM', 4, 'REDUCCION', False, 3.0, 3.0, 'mL/kg/h', '2–4 h', 'Reducción progresiva'), ('C_AM', 5, 'REDUCCION', False, 2.0, 2.0, 'mL/kg/h', '24–48 h', 'Reducción progresiva')]

CORTES_IMC_DATA = [('ADULTO', 'bajo', 'Bajo peso', None, 18.5, 1, False, False, 1), ('ADULTO', 'normal', 'Normal', 18.5, 24.99, 0, False, False, 2), ('ADULTO', 'sobrepeso', 'Sobrepeso', 25.0, 29.99, 1, True, False, 3), ('ADULTO', 'obesidad', 'Obesidad', 30.0, 39.99, 1, True, False, 4), ('ADULTO', 'obesidad_morbida', 'Obesidad mórbida', 40.0, None, 2, True, True, 5), ('MENOR_5', 'delgadez_severa', 'Delgadez severa', None, -3.01, 2, False, False, 1), ('MENOR_5', 'delgadez', 'Delgadez', -3.0, -2.01, 1, False, False, 2), ('MENOR_5', 'normal', 'Normal', -2.0, 1.0, 0, False, False, 3), ('MENOR_5', 'riesgo_sobrepeso', 'Riesgo de sobrepeso', 1.01, 2.0, 1, False, False, 4), ('MENOR_5', 'sobrepeso', 'Sobrepeso', 2.01, 3.0, 1, True, False, 5), ('MENOR_5', 'obesidad', 'Obesidad', 3.01, None, 2, True, False, 6), ('DE_5_A_19', 'delgadez_severa', 'Delgadez severa', None, -3.01, 2, False, False, 1), ('DE_5_A_19', 'delgadez', 'Delgadez', -3.0, -2.01, 1, False, False, 2), ('DE_5_A_19', 'normal', 'Normal', -2.0, 1.0, 0, False, False, 3), ('DE_5_A_19', 'sobrepeso', 'Sobrepeso', 1.01, 2.0, 1, True, False, 4), ('DE_5_A_19', 'obesidad', 'Obesidad', 2.01, None, 2, True, False, 5)]

POSOLOGIA_PARACETAMOL_DATA = [('ADULTO', 'Adulto (>=18 años)', 500.0, 1000.0, False, 'cada 6–8 horas', None, 4000.0, 'mg/día', 'Solo si hay fiebre. Máximo 4 g al día. Precaución en hepatopatía o enfermedad renal.'), ('NINO', 'Niño (<18 años)', 10.0, 15.0, True, 'cada 6 horas', 5, 75.0, 'mg/kg/día', 'Solo si hay fiebre. Calcular con peso real; máximo 5 dosis en 24 h y 75 mg/kg/día.')]

PRESENTACIONES_PARACETAMOL_DATA = [('24', 'Jarabe 120 mg/5 mL', 24.0, None, None, None, None, 'Dividir dosis (mg) entre 24 para obtener mL por toma.', 1), ('32', 'Jarabe 160 mg/5 mL', 32.0, None, None, None, None, 'Dividir dosis (mg) entre 32 para obtener mL por toma.', 2), ('100', 'Gotas 100 mg/mL (1 mL = 20 gotas)', 100.0, None, 20, 5.0, None, 'Se asume 1 gota = 5 mg; verificar la equivalencia en el frasco.', 3), ('500x', 'Tableta 500 mg', None, 500.0, None, None, 33.0, 'No permite ajustar bien la dosis por peso en niños <33 kg.', 4)]

CONTRAINDICACIONES_DATA = [('aas', 'Ácido acetilsalicílico (Aspirina / AAS)', True, None, 'PROHIBIDO_ABSOLUTO', 'Riesgo de sangrado y síndrome de Reye; prohibido por cualquier vía.', 1), ('aine', 'AINEs (diclofenaco, naproxeno, ibuprofeno y otros)', True, None, 'PROHIBIDO_ABSOLUTO', 'Riesgo de hemorragia digestiva y daño renal; prohibido por cualquier vía.', 2), ('corticoide', 'Corticoides', True, None, 'PROHIBIDO_ABSOLUTO', 'Contraindicados en manejo habitual de dengue por ninguna vía.', 3), ('metamizol_ev', 'Metamizol parenteral', True, None, 'PROHIBIDO_ABSOLUTO', 'Riesgo de hipotensión grave; prohibido por vía parenteral.', 4), ('antiemetico_b2', 'Antieméticos', False, 'B2', 'EVITAR_EN_GRUPO', 'Evitar en Grupo B2 según flujograma y NTS 211.', 5), ('antialgico_b2', 'Antiálgicos', False, 'B2', 'EVITAR_EN_GRUPO', 'Evitar en Grupo B2 según flujograma y NTS 211.', 6), ('diuretico_b2', 'Diuréticos', False, 'B2', 'EVITAR_EN_GRUPO', 'Evitar en Grupo B2; interfieren con valoración de volemia y diuresis.', 7)]

INDICACIONES_DATA = [('FIEBRE_MEDIOS_FISICOS_01', 'FIEBRE_MEDIOS_FISICOS', None, 'Antes de dar paracetamol, usar medios físicos: baño tibio de 10 a 15 minutos (agua 2 °C por debajo de la temperatura del paciente).', 1), ('ALARMA_EDU_01', 'ALARMA_EDUCACION', None, 'Dolor abdominal intenso y continuo', 1), ('ALARMA_EDU_02', 'ALARMA_EDUCACION', None, 'Vómitos persistentes', 2), ('ALARMA_EDU_03', 'ALARMA_EDUCACION', None, 'Sangrado por encías, nariz o piel', 3), ('ALARMA_EDU_04', 'ALARMA_EDUCACION', None, 'Somnolencia, irritabilidad o decaimiento', 4), ('ALARMA_EDU_05', 'ALARMA_EDUCACION', None, 'Orina poco o nada (menos de 1 vez cada 6 h)', 5), ('ALARMA_EDU_06', 'ALARMA_EDUCACION', None, 'Frialdad de manos y pies, mareo o desmayo', 6), ('SEG_A_01', 'SEGUIMIENTO', 'A', 'Reposo en casa, uso de mosquitero y entrega de carnet de seguimiento.', 1), ('SEG_A_02', 'SEGUIMIENTO', 'A', 'Control cada 24 h hasta 24–48 h después de caer la fiebre; si aparece un signo de alarma acudir de inmediato (se maneja como B2).', 2), ('SEG_B1_01', 'SEGUIMIENTO', 'B1', 'Monitoreo cada hora y vigilancia de signos de alarma al caer la fiebre; seguimiento 24–48 h después.', 3), ('ALTA_01', 'CRITERIO_ALTA', None, 'Afebril más de 48 horas sin antipirético.', 1), ('ALTA_02', 'CRITERIO_ALTA', None, 'Buen estado general, hemodinamia estable, diuresis adecuada y sin dificultad respiratoria.', 2), ('ALTA_03', 'CRITERIO_ALTA', None, 'Luego de 7 días de enfermedad desde el inicio de fiebre.', 3), ('GRAL_01', 'REGLA_GENERAL', None, 'Notificar y llenar la ficha clínico-epidemiológica.', 1), ('GRAL_02', 'REGLA_GENERAL', None, 'Reclasificar en cada control: el paciente puede cambiar de grupo.', 2), ('GRAL_03', 'REGLA_GENERAL', None, 'El hematocrito o las plaquetas no deben retrasar la hidratación.', 3), ('GRAL_04', 'REGLA_GENERAL', None, 'Presión elevada (>=140/90 en adultos): valorar HTA y marcarla como comorbilidad.', 4), ('GRAL_05', 'REGLA_GENERAL', None, 'Gestante: manejo conjunto con Ginecología y vigilancia fetal.', 5), ('GRAL_06', 'REGLA_GENERAL', None, 'Menor de 1 año o mayor de 65 años: hidratar con cuidado y monitoreo estrecho.', 6)]

ANEXO12_DATA = [('F', '<7d', '<7 días', 1, 0, 7, None, 62.5, 42.1, 71.8, 50.5, 81.1, 58.9, 48.9, 57.6, 66.3), ('F', '8-30d', '8–30 días', 2, 8, 30, None, 69.7, 39.2, 81.7, 50.7, 93.7, 62.2, 49.4, 61.1, 72.7), ('F', '1-5m', '1–5 meses', 3, 31, 180, None, 79.8, 38.9, 92.0, 49.5, 104.2, 60.1, 52.5, 63.7, 74.8), ('F', '6-11m', '6–11 meses', 4, 181, 364, None, 79.9, 42.9, 94.5, 52.5, 109.1, 62.1, 55.2, 66.5, 77.8), ('F', '1', '1 año', 5, None, None, 1, 80.2, 43.2, 93.0, 52.4, 105.8, 61.6, 55.5, 65.9, 76.3), ('F', '2', '2 años', 6, None, None, 2, 83.7, 48.2, 94.6, 57.0, 105.5, 65.8, 60.1, 69.5, 79.1), ('F', '3', '3 años', 7, None, None, 3, 79.9, 45.3, 92.6, 55.1, 105.3, 64.9, 56.8, 67.6, 78.4), ('F', '4', '4 años', 8, None, None, 4, 77.6, 45.3, 90.7, 54.5, 103.8, 63.7, 56.1, 66.6, 77.1), ('F', '5', '5 años', 9, None, None, 5, 83.5, 47.4, 94.1, 57.3, 104.7, 67.2, 59.4, 69.6, 79.7), ('F', '6', '6 años', 10, None, None, 6, 84.9, 49.1, 95.5, 59.3, 106.1, 69.5, 61.1, 71.4, 81.7), ('F', '7', '7 años', 11, None, None, 7, 86.1, 49.4, 96.4, 59.7, 106.7, 70.0, 61.6, 71.9, 82.2), ('F', '8', '8 años', 12, None, None, 8, 88.0, 50.9, 98.3, 61.0, 108.6, 71.1, 63.3, 73.4, 83.6), ('F', '9', '9 años', 13, None, None, 9, 89.4, 52.5, 100.2, 62.7, 111.0, 72.9, 64.8, 75.2, 85.6), ('F', '10', '10 años', 14, None, None, 10, 90.9, 53.2, 101.8, 63.1, 112.7, 73.0, 65.8, 76.1, 86.2), ('F', '11', '11 años', 15, None, None, 11, 93.5, 54.4, 104.6, 64.5, 115.7, 74.6, 67.4, 77.9, 88.3), ('F', '12', '12 años', 16, None, None, 12, 96.0, 57.4, 107.5, 67.1, 119.0, 76.8, 70.3, 80.6, 90.7), ('F', '13', '13 años', 17, None, None, 13, 95.1, 56.7, 107.2, 67.4, 119.3, 78.1, 69.5, 80.7, 91.8), ('F', '14', '14 años', 18, None, None, 14, 96.0, 57.0, 107.8, 67.6, 119.6, 78.2, 70.1, 81.1, 92.1), ('F', '15', '15 años', 19, None, None, 15, 96.1, 56.0, 107.5, 66.2, 118.9, 76.4, 69.4, 80.1, 90.6), ('F', '16', '16 años', 20, None, None, 16, 97.9, 56.3, 109.1, 67.0, 120.3, 77.7, 70.2, 81.1, 91.9), ('F', '17', '17 años', 21, None, None, 17, 98.8, 57.5, 109.9, 67.6, 121.0, 77.7, 71.3, 81.7, 92.1), ('F', '18', '18 años', 22, None, None, 18, 99.1, 57.0, 110.0, 67.4, 120.9, 77.8, 71.1, 81.6, 92.2), ('M', '<7d', '<7 días', 1, 0, 7, None, 63.1, 42.2, 72.5, 51.1, 82.3, 60.0, 49.2, 58.3, 67.4), ('M', '8-30d', '8–30 días', 2, 8, 30, None, 79.9, 39.1, 82.0, 50.3, 93.1, 61.5, 52.7, 60.9, 72.1), ('M', '1-5m', '1–5 meses', 3, 31, 180, None, 81.8, 36.6, 93.0, 47.8, 105.9, 59.0, 51.1, 62.9, 74.6), ('M', '6-11m', '6–11 meses', 4, 181, 364, None, 80.6, 43.3, 95.4, 53.3, 110.2, 63.2, 55.8, 67.3, 78.9), ('M', '1', '1 año', 5, None, None, 1, 81.4, 44.0, 93.6, 53.0, 105.8, 62.0, 56.5, 66.5, 76.6), ('M', '2', '2 años', 6, None, None, 2, 84.2, 47.9, 95.0, 56.5, 105.8, 65.1, 60.1, 69.3, 78.7), ('M', '3', '3 años', 7, None, None, 3, 80.8, 44.9, 93.5, 54.3, 106.2, 63.7, 56.9, 67.4, 77.9), ('M', '4', '4 años', 8, None, None, 4, 78.7, 44.5, 90.8, 53.9, 102.9, 63.3, 55.9, 66.2, 76.5), ('M', '5', '5 años', 9, None, None, 5, 83.4, 47.7, 94.3, 57.4, 105.2, 67.1, 59.6, 69.7, 79.8), ('M', '6', '6 años', 10, None, None, 6, 86.1, 48.5, 96.2, 58.5, 106.3, 68.5, 61.1, 71.1, 81.1), ('M', '7', '7 años', 11, None, None, 7, 87.4, 50.5, 97.8, 60.7, 108.2, 70.9, 62.8, 73.1, 83.3), ('M', '8', '8 años', 12, None, None, 8, 88.7, 51.6, 98.7, 61.6, 108.7, 71.6, 64.1, 74.1, 84.1), ('M', '9', '9 años', 13, None, None, 9, 90.6, 52.6, 100.7, 62.6, 110.1, 72.6, 65.3, 75.3, 85.1), ('M', '10', '10 años', 14, None, None, 10, 91.4, 54.1, 101.9, 63.6, 112.4, 73.1, 66.5, 76.4, 86.2), ('M', '11', '11 años', 15, None, None, 11, 92.4, 53.6, 103.2, 63.4, 114.0, 73.2, 66.5, 76.7, 86.8), ('M', '12', '12 años', 16, None, None, 12, 95.0, 55.8, 105.8, 65.6, 116.6, 75.4, 68.9, 79.1, 88.9), ('M', '13', '13 años', 17, None, None, 13, 95.2, 54.7, 107.8, 65.5, 120.4, 76.3, 68.2, 79.6, 91.1), ('M', '14', '14 años', 18, None, None, 14, 97.2, 55.3, 110.1, 66.2, 123.0, 77.1, 69.3, 80.8, 92.4), ('M', '15', '15 años', 19, None, None, 15, 100.5, 55.2, 113.0, 66.2, 125.5, 77.2, 70.3, 81.8, 93.3), ('M', '16', '16 años', 20, None, None, 16, 102.4, 56.3, 114.7, 67.4, 127.0, 78.5, 71.7, 83.2, 94.7), ('M', '17', '17 años', 21, None, None, 17, 105.4, 59.8, 117.6, 70.2, 129.8, 80.6, 75.1, 86.1, 97.1), ('M', '18', '18 años', 22, None, None, 18, 106.3, 61.8, 118.7, 71.9, 131.1, 82.0, 76.6, 87.5, 98.4)]

TABLA20_DATA = [(1, 5, 77.2, 85.0, 98.0, 102.0, 114.0, 40.0, 52.0, 54.0, 66.0), (1, 10, 78.3, 85.0, 99.0, 102.0, 114.0, 40.0, 52.0, 54.0, 66.0), (1, 25, 80.2, 86.0, 99.0, 103.0, 115.0, 40.0, 53.0, 55.0, 67.0), (1, 50, 82.4, 86.0, 100.0, 103.0, 115.0, 41.0, 53.0, 55.0, 67.0), (1, 75, 84.6, 87.0, 100.0, 104.0, 116.0, 41.0, 54.0, 56.0, 68.0), (1, 90, 86.7, 88.0, 101.0, 105.0, 117.0, 42.0, 54.0, 57.0, 69.0), (1, 95, 87.9, 88.0, 101.0, 105.0, 117.0, 42.0, 54.0, 57.0, 69.0), (2, 5, 86.1, 87.0, 100.0, 104.0, 116.0, 43.0, 55.0, 57.0, 69.0), (2, 10, 87.4, 87.0, 100.0, 105.0, 117.0, 43.0, 55.0, 58.0, 70.0), (2, 25, 89.6, 88.0, 101.0, 105.0, 117.0, 44.0, 56.0, 58.0, 70.0), (2, 50, 92.1, 89.0, 102.0, 106.0, 118.0, 44.0, 56.0, 59.0, 71.0), (2, 75, 94.7, 89.0, 103.0, 107.0, 119.0, 45.0, 57.0, 60.0, 72.0), (2, 90, 97.1, 90.0, 103.0, 107.0, 119.0, 46.0, 58.0, 61.0, 73.0), (2, 95, 98.5, 91.0, 104.0, 108.0, 120.0, 46.0, 58.0, 61.0, 73.0), (3, 5, 92.5, 88.0, 101.0, 106.0, 118.0, 45.0, 58.0, 60.0, 72.0), (3, 10, 93.9, 89.0, 102.0, 106.0, 118.0, 46.0, 58.0, 61.0, 73.0), (3, 25, 96.3, 89.0, 102.0, 107.0, 119.0, 46.0, 59.0, 61.0, 73.0), (3, 50, 99.0, 90.0, 103.0, 107.0, 119.0, 47.0, 59.0, 62.0, 74.0), (3, 75, 101.8, 91.0, 104.0, 108.0, 120.0, 48.0, 60.0, 63.0, 75.0), (3, 90, 104.3, 92.0, 105.0, 109.0, 121.0, 49.0, 61.0, 64.0, 76.0), (3, 95, 105.8, 92.0, 105.0, 109.0, 121.0, 49.0, 61.0, 64.0, 76.0), (4, 5, 98.5, 90.0, 102.0, 107.0, 119.0, 48.0, 60.0, 63.0, 75.0), (4, 10, 100.2, 90.0, 103.0, 107.0, 119.0, 49.0, 61.0, 64.0, 76.0), (4, 25, 102.9, 91.0, 104.0, 108.0, 120.0, 49.0, 62.0, 65.0, 77.0), (4, 50, 105.9, 92.0, 105.0, 108.0, 120.0, 50.0, 62.0, 66.0, 78.0), (4, 75, 108.9, 93.0, 105.0, 109.0, 121.0, 51.0, 63.0, 67.0, 79.0), (4, 90, 111.5, 94.0, 106.0, 110.0, 122.0, 52.0, 64.0, 67.0, 79.0), (4, 95, 113.2, 94.0, 107.0, 110.0, 122.0, 52.0, 64.0, 68.0, 80.0), (5, 5, 104.4, 91.0, 103.0, 107.0, 119.0, 51.0, 63.0, 66.0, 78.0), (5, 10, 106.2, 92.0, 104.0, 108.0, 120.0, 51.0, 64.0, 67.0, 79.0), (5, 25, 109.1, 93.0, 105.0, 109.0, 121.0, 52.0, 65.0, 68.0, 80.0), (5, 50, 112.4, 94.0, 106.0, 109.0, 121.0, 53.0, 65.0, 69.0, 81.0), (5, 75, 115.7, 95.0, 107.0, 110.0, 122.0, 54.0, 66.0, 70.0, 82.0), (5, 90, 118.6, 96.0, 108.0, 111.0, 123.0, 55.0, 67.0, 70.0, 82.0), (5, 95, 120.3, 96.0, 108.0, 112.0, 124.0, 55.0, 67.0, 71.0, 83.0), (6, 5, 110.3, 93.0, 105.0, 108.0, 120.0, 54.0, 66.0, 69.0, 81.0), (6, 10, 112.2, 93.0, 105.0, 109.0, 121.0, 54.0, 66.0, 70.0, 82.0), (6, 25, 115.3, 94.0, 106.0, 110.0, 122.0, 55.0, 67.0, 70.0, 82.0), (6, 50, 118.9, 95.0, 107.0, 111.0, 123.0, 56.0, 68.0, 71.0, 83.0), (6, 75, 122.4, 96.0, 109.0, 112.0, 124.0, 57.0, 68.0, 72.0, 84.0), (6, 90, 125.6, 97.0, 110.0, 113.0, 125.0, 57.0, 69.0, 72.0, 84.0), (6, 95, 127.5, 98.0, 110.0, 114.0, 126.0, 58.0, 69.0, 73.0, 85.0), (7, 5, 116.1, 94.0, 106.0, 110.0, 122.0, 56.0, 68.0, 71.0, 83.0), (7, 10, 118.0, 94.0, 107.0, 110.0, 122.0, 56.0, 68.0, 71.0, 83.0), (7, 25, 121.4, 95.0, 108.0, 111.0, 123.0, 57.0, 69.0, 72.0, 84.0), (7, 50, 125.1, 97.0, 109.0, 112.0, 124.0, 58.0, 70.0, 73.0, 85.0), (7, 75, 128.9, 98.0, 110.0, 114.0, 126.0, 58.0, 70.0, 73.0, 85.0), (7, 90, 132.4, 98.0, 111.0, 115.0, 127.0, 59.0, 71.0, 74.0, 86.0), (7, 95, 134.5, 99.0, 111.0, 116.0, 128.0, 59.0, 71.0, 74.0, 86.0), (8, 5, 121.4, 95.0, 107.0, 111.0, 123.0, 57.0, 69.0, 72.0, 84.0), (8, 10, 123.5, 96.0, 108.0, 112.0, 124.0, 57.0, 70.0, 73.0, 85.0), (8, 25, 127.0, 97.0, 109.0, 112.0, 124.0, 58.0, 70.0, 73.0, 85.0), (8, 50, 131.0, 98.0, 110.0, 114.0, 126.0, 59.0, 71.0, 74.0, 86.0), (8, 75, 135.1, 99.0, 111.0, 115.0, 127.0, 59.0, 72.0, 75.0, 87.0), (8, 90, 138.8, 99.0, 112.0, 116.0, 128.0, 60.0, 72.0, 75.0, 87.0), (8, 95, 141.0, 100.0, 112.0, 117.0, 129.0, 60.0, 73.0, 75.0, 87.0), (9, 5, 126.0, 96.0, 107.0, 112.0, 124.0, 57.0, 70.0, 74.0, 86.0), (9, 10, 128.3, 97.0, 108.0, 112.0, 124.0, 58.0, 71.0, 74.0, 86.0), (9, 25, 132.1, 98.0, 109.0, 113.0, 125.0, 59.0, 72.0, 75.0, 87.0), (9, 50, 136.3, 99.0, 110.0, 115.0, 127.0, 60.0, 73.0, 76.0, 88.0), (9, 75, 140.7, 100.0, 112.0, 116.0, 128.0, 61.0, 74.0, 76.0, 88.0), (9, 90, 144.7, 101.0, 113.0, 118.0, 130.0, 62.0, 74.0, 77.0, 89.0), (9, 95, 147.1, 101.0, 114.0, 119.0, 131.0, 62.0, 74.0, 77.0, 89.0), (10, 5, 130.2, 97.0, 108.0, 112.0, 124.0, 59.0, 72.0, 76.0, 88.0), (10, 10, 132.7, 98.0, 109.0, 113.0, 125.0, 60.0, 73.0, 76.0, 88.0), (10, 25, 136.7, 99.0, 111.0, 114.0, 126.0, 61.0, 74.0, 77.0, 89.0), (10, 50, 141.3, 100.0, 112.0, 116.0, 128.0, 62.0, 74.0, 77.0, 89.0), (10, 75, 145.9, 101.0, 113.0, 118.0, 130.0, 63.0, 75.0, 78.0, 90.0), (10, 90, 150.1, 102.0, 115.0, 120.0, 132.0, 63.0, 75.0, 78.0, 90.0), (10, 95, 152.7, 103.0, 116.0, 121.0, 133.0, 64.0, 76.0, 78.0, 90.0), (11, 5, 134.7, 99.0, 110.0, 114.0, 126.0, 61.0, 74.0, 77.0, 89.0), (11, 10, 137.3, 99.0, 111.0, 114.0, 126.0, 61.0, 74.0, 78.0, 90.0), (11, 25, 141.5, 101.0, 112.0, 116.0, 128.0, 62.0, 75.0, 78.0, 90.0), (11, 50, 146.4, 102.0, 114.0, 118.0, 130.0, 63.0, 75.0, 78.0, 90.0), (11, 75, 151.3, 103.0, 116.0, 120.0, 132.0, 63.0, 75.0, 78.0, 90.0), (11, 90, 155.8, 104.0, 117.0, 123.0, 135.0, 63.0, 76.0, 78.0, 90.0), (11, 95, 158.6, 106.0, 118.0, 124.0, 136.0, 63.0, 76.0, 78.0, 90.0), (12, 5, 140.3, 101.0, 113.0, 116.0, 128.0, 61.0, 75.0, 78.0, 90.0), (12, 10, 143.0, 101.0, 114.0, 117.0, 129.0, 62.0, 75.0, 78.0, 90.0), (12, 25, 147.5, 102.0, 115.0, 118.0, 130.0, 62.0, 75.0, 78.0, 90.0), (12, 50, 152.7, 104.0, 117.0, 121.0, 133.0, 62.0, 75.0, 78.0, 90.0), (12, 75, 157.9, 106.0, 119.0, 124.0, 136.0, 62.0, 75.0, 78.0, 90.0), (12, 90, 162.6, 108.0, 121.0, 126.0, 138.0, 63.0, 76.0, 79.0, 91.0), (12, 95, 165.5, 109.0, 122.0, 128.0, 140.0, 63.0, 76.0, 79.0, 91.0), (13, 5, 147.0, 103.0, 115.0, 119.0, 131.0, 61.0, 74.0, 78.0, 90.0), (13, 10, 150.0, 104.0, 116.0, 120.0, 132.0, 60.0, 74.0, 78.0, 90.0), (13, 25, 154.9, 105.0, 118.0, 122.0, 134.0, 61.0, 74.0, 78.0, 90.0), (13, 50, 160.3, 108.0, 121.0, 125.0, 137.0, 62.0, 75.0, 78.0, 90.0), (13, 75, 165.7, 110.0, 124.0, 128.0, 140.0, 63.0, 76.0, 80.0, 92.0), (13, 90, 170.5, 111.0, 126.0, 130.0, 142.0, 64.0, 77.0, 81.0, 93.0), (13, 95, 173.4, 112.0, 126.0, 131.0, 143.0, 65.0, 77.0, 81.0, 93.0), (14, 5, 153.8, 105.0, 119.0, 123.0, 135.0, 60.0, 74.0, 77.0, 89.0), (14, 10, 156.9, 106.0, 120.0, 125.0, 137.0, 60.0, 74.0, 78.0, 90.0), (14, 25, 162.0, 109.0, 123.0, 127.0, 139.0, 62.0, 75.0, 79.0, 91.0), (14, 50, 167.5, 111.0, 126.0, 130.0, 142.0, 64.0, 77.0, 81.0, 93.0), (14, 75, 172.7, 112.0, 127.0, 132.0, 144.0, 65.0, 78.0, 82.0, 94.0), (14, 90, 177.4, 113.0, 128.0, 133.0, 145.0, 66.0, 79.0, 83.0, 95.0), (14, 95, 180.1, 113.0, 129.0, 134.0, 146.0, 67.0, 80.0, 84.0, 96.0), (15, 5, 159.0, 108.0, 123.0, 127.0, 139.0, 61.0, 75.0, 78.0, 90.0), (15, 10, 162.0, 110.0, 124.0, 129.0, 141.0, 62.0, 76.0, 79.0, 91.0), (15, 25, 166.9, 112.0, 126.0, 131.0, 143.0, 64.0, 78.0, 81.0, 93.0), (15, 50, 172.2, 113.0, 128.0, 132.0, 144.0, 65.0, 79.0, 83.0, 95.0), (15, 75, 177.2, 114.0, 129.0, 134.0, 146.0, 66.0, 80.0, 84.0, 96.0), (15, 90, 181.6, 114.0, 130.0, 135.0, 147.0, 67.0, 81.0, 85.0, 97.0), (15, 95, 184.2, 114.0, 130.0, 135.0, 147.0, 68.0, 81.0, 85.0, 97.0), (16, 5, 162.1, 111.0, 126.0, 130.0, 142.0, 63.0, 77.0, 80.0, 92.0), (16, 10, 165.0, 112.0, 127.0, 131.0, 143.0, 64.0, 78.0, 81.0, 93.0), (16, 25, 169.6, 114.0, 128.0, 133.0, 145.0, 66.0, 79.0, 83.0, 95.0), (16, 50, 174.6, 115.0, 129.0, 134.0, 146.0, 67.0, 80.0, 84.0, 96.0), (16, 75, 179.5, 115.0, 131.0, 135.0, 147.0, 68.0, 81.0, 85.0, 97.0), (16, 90, 183.8, 116.0, 131.0, 136.0, 148.0, 69.0, 82.0, 86.0, 98.0), (16, 95, 186.4, 116.0, 132.0, 137.0, 149.0, 69.0, 82.0, 86.0, 98.0), (17, 5, 163.8, 114.0, 128.0, 132.0, 144.0, 65.0, 78.0, 81.0, 93.0), (17, 10, 166.5, 115.0, 129.0, 133.0, 145.0, 66.0, 79.0, 82.0, 94.0), (17, 25, 170.9, 116.0, 130.0, 134.0, 146.0, 67.0, 80.0, 84.0, 96.0), (17, 50, 175.8, 117.0, 131.0, 135.0, 147.0, 68.0, 81.0, 85.0, 97.0), (17, 75, 180.7, 117.0, 132.0, 137.0, 149.0, 69.0, 82.0, 86.0, 98.0), (17, 90, 184.9, 118.0, 133.0, 138.0, 150.0, 70.0, 82.0, 86.0, 98.0), (17, 95, 187.5, 118.0, 134.0, 138.0, 150.0, 70.0, 83.0, 87.0, 99.0)]

WHO_BMI_LMS_DATA = [('M', 0, -0.3053, 13.4069, 0.0956, 'Patrones OMS 2006 (0–5 años)'), ('M', 1, 0.2708, 14.9441, 0.09027, 'Patrones OMS 2006 (0–5 años)'), ('M', 2, 0.1118, 16.3195, 0.08677, 'Patrones OMS 2006 (0–5 años)'), ('M', 3, 0.0068, 16.8987, 0.08495, 'Patrones OMS 2006 (0–5 años)'), ('M', 4, -0.0727, 17.1579, 0.08378, 'Patrones OMS 2006 (0–5 años)'), ('M', 5, -0.137, 17.2919, 0.08296, 'Patrones OMS 2006 (0–5 años)'), ('M', 6, -0.1913, 17.3422, 0.08234, 'Patrones OMS 2006 (0–5 años)'), ('M', 7, -0.2385, 17.3288, 0.08183, 'Patrones OMS 2006 (0–5 años)'), ('M', 8, -0.2802, 17.2647, 0.0814, 'Patrones OMS 2006 (0–5 años)'), ('M', 9, -0.3176, 17.1662, 0.08102, 'Patrones OMS 2006 (0–5 años)'), ('M', 10, -0.3516, 17.0488, 0.08068, 'Patrones OMS 2006 (0–5 años)'), ('M', 11, -0.3828, 16.9239, 0.08037, 'Patrones OMS 2006 (0–5 años)'), ('M', 12, -0.4115, 16.7981, 0.08009, 'Patrones OMS 2006 (0–5 años)'), ('M', 13, -0.4382, 16.6743, 0.07982, 'Patrones OMS 2006 (0–5 años)'), ('M', 14, -0.463, 16.5548, 0.07958, 'Patrones OMS 2006 (0–5 años)'), ('M', 15, -0.4863, 16.4409, 0.07935, 'Patrones OMS 2006 (0–5 años)'), ('M', 16, -0.5082, 16.3335, 0.07913, 'Patrones OMS 2006 (0–5 años)'), ('M', 17, -0.5289, 16.2329, 0.07892, 'Patrones OMS 2006 (0–5 años)'), ('M', 18, -0.5484, 16.1392, 0.07873, 'Patrones OMS 2006 (0–5 años)'), ('M', 19, -0.5669, 16.0528, 0.07854, 'Patrones OMS 2006 (0–5 años)'), ('M', 20, -0.5846, 15.9743, 0.07836, 'Patrones OMS 2006 (0–5 años)'), ('M', 21, -0.6014, 15.9039, 0.07818, 'Patrones OMS 2006 (0–5 años)'), ('M', 22, -0.6174, 15.8412, 0.07802, 'Patrones OMS 2006 (0–5 años)'), ('M', 23, -0.6328, 15.7852, 0.07786, 'Patrones OMS 2006 (0–5 años)'), ('M', 24, -0.6187, 16.0189, 0.07785, 'Patrones OMS 2006 (0–5 años)'), ('M', 25, -0.584, 15.98, 0.07792, 'Patrones OMS 2006 (0–5 años)'), ('M', 26, -0.5497, 15.9414, 0.078, 'Patrones OMS 2006 (0–5 años)'), ('M', 27, -0.5166, 15.9036, 0.07808, 'Patrones OMS 2006 (0–5 años)'), ('M', 28, -0.485, 15.8667, 0.07818, 'Patrones OMS 2006 (0–5 años)'), ('M', 29, -0.4552, 15.8306, 0.07829, 'Patrones OMS 2006 (0–5 años)'), ('M', 30, -0.4274, 15.7953, 0.07841, 'Patrones OMS 2006 (0–5 años)'), ('M', 31, -0.4016, 15.7606, 0.07854, 'Patrones OMS 2006 (0–5 años)'), ('M', 32, -0.3782, 15.7267, 0.07867, 'Patrones OMS 2006 (0–5 años)'), ('M', 33, -0.3572, 15.6934, 0.07882, 'Patrones OMS 2006 (0–5 años)'), ('M', 34, -0.3388, 15.661, 0.07897, 'Patrones OMS 2006 (0–5 años)'), ('M', 35, -0.3231, 15.6294, 0.07914, 'Patrones OMS 2006 (0–5 años)'), ('M', 36, -0.3101, 15.5988, 0.07931, 'Patrones OMS 2006 (0–5 años)'), ('M', 37, -0.3, 15.5693, 0.0795, 'Patrones OMS 2006 (0–5 años)'), ('M', 38, -0.2927, 15.541, 0.07969, 'Patrones OMS 2006 (0–5 años)'), ('M', 39, -0.2884, 15.514, 0.0799, 'Patrones OMS 2006 (0–5 años)'), ('M', 40, -0.2869, 15.4885, 0.08012, 'Patrones OMS 2006 (0–5 años)'), ('M', 41, -0.2881, 15.4645, 0.08036, 'Patrones OMS 2006 (0–5 años)'), ('M', 42, -0.2919, 15.442, 0.08061, 'Patrones OMS 2006 (0–5 años)'), ('M', 43, -0.2981, 15.421, 0.08087, 'Patrones OMS 2006 (0–5 años)'), ('M', 44, -0.3067, 15.4013, 0.08115, 'Patrones OMS 2006 (0–5 años)'), ('M', 45, -0.3174, 15.3827, 0.08144, 'Patrones OMS 2006 (0–5 años)'), ('M', 46, -0.3303, 15.3652, 0.08174, 'Patrones OMS 2006 (0–5 años)'), ('M', 47, -0.3452, 15.3485, 0.08205, 'Patrones OMS 2006 (0–5 años)'), ('M', 48, -0.3622, 15.3326, 0.08238, 'Patrones OMS 2006 (0–5 años)'), ('M', 49, -0.3811, 15.3174, 0.08272, 'Patrones OMS 2006 (0–5 años)'), ('M', 50, -0.4019, 15.3029, 0.08307, 'Patrones OMS 2006 (0–5 años)'), ('M', 51, -0.4245, 15.2891, 0.08343, 'Patrones OMS 2006 (0–5 años)'), ('M', 52, -0.4488, 15.2759, 0.0838, 'Patrones OMS 2006 (0–5 años)'), ('M', 53, -0.4747, 15.2633, 0.08418, 'Patrones OMS 2006 (0–5 años)'), ('M', 54, -0.5019, 15.2514, 0.08457, 'Patrones OMS 2006 (0–5 años)'), ('M', 55, -0.5303, 15.24, 0.08496, 'Patrones OMS 2006 (0–5 años)'), ('M', 56, -0.5599, 15.2291, 0.08536, 'Patrones OMS 2006 (0–5 años)'), ('M', 57, -0.5905, 15.2188, 0.08577, 'Patrones OMS 2006 (0–5 años)'), ('M', 58, -0.6223, 15.2091, 0.08617, 'Patrones OMS 2006 (0–5 años)'), ('M', 59, -0.6552, 15.2, 0.08659, 'Patrones OMS 2006 (0–5 años)'), ('M', 60, -0.6892, 15.1916, 0.087, 'Patrones OMS 2006 (0–5 años)'), ('M', 61, -0.7387, 15.2641, 0.0839, 'Referencia OMS 2007 (5–19 años)'), ('M', 62, -0.7621, 15.2616, 0.08414, 'Referencia OMS 2007 (5–19 años)'), ('M', 63, -0.7856, 15.2604, 0.08439, 'Referencia OMS 2007 (5–19 años)'), ('M', 64, -0.8089, 15.2605, 0.08464, 'Referencia OMS 2007 (5–19 años)'), ('M', 65, -0.8322, 15.2619, 0.0849, 'Referencia OMS 2007 (5–19 años)'), ('M', 66, -0.8554, 15.2645, 0.08516, 'Referencia OMS 2007 (5–19 años)'), ('M', 67, -0.8785, 15.2684, 0.08543, 'Referencia OMS 2007 (5–19 años)'), ('M', 68, -0.9015, 15.2737, 0.0857, 'Referencia OMS 2007 (5–19 años)'), ('M', 69, -0.9243, 15.2801, 0.08597, 'Referencia OMS 2007 (5–19 años)'), ('M', 70, -0.9471, 15.2877, 0.08625, 'Referencia OMS 2007 (5–19 años)'), ('M', 71, -0.9697, 15.2965, 0.08653, 'Referencia OMS 2007 (5–19 años)'), ('M', 72, -0.9921, 15.3062, 0.08682, 'Referencia OMS 2007 (5–19 años)'), ('M', 73, -1.0144, 15.3169, 0.08711, 'Referencia OMS 2007 (5–19 años)'), ('M', 74, -1.0365, 15.3285, 0.08741, 'Referencia OMS 2007 (5–19 años)'), ('M', 75, -1.0584, 15.3408, 0.08771, 'Referencia OMS 2007 (5–19 años)'), ('M', 76, -1.0801, 15.354, 0.08802, 'Referencia OMS 2007 (5–19 años)'), ('M', 77, -1.1017, 15.3679, 0.08833, 'Referencia OMS 2007 (5–19 años)'), ('M', 78, -1.123, 15.3825, 0.08865, 'Referencia OMS 2007 (5–19 años)'), ('M', 79, -1.1441, 15.3978, 0.08898, 'Referencia OMS 2007 (5–19 años)'), ('M', 80, -1.1649, 15.4137, 0.08931, 'Referencia OMS 2007 (5–19 años)'), ('M', 81, -1.1856, 15.4302, 0.08964, 'Referencia OMS 2007 (5–19 años)'), ('M', 82, -1.206, 15.4473, 0.08998, 'Referencia OMS 2007 (5–19 años)'), ('M', 83, -1.2261, 15.465, 0.09033, 'Referencia OMS 2007 (5–19 años)'), ('M', 84, -1.246, 15.4832, 0.09068, 'Referencia OMS 2007 (5–19 años)'), ('M', 85, -1.2656, 15.5019, 0.09103, 'Referencia OMS 2007 (5–19 años)'), ('M', 86, -1.2849, 15.521, 0.09139, 'Referencia OMS 2007 (5–19 años)'), ('M', 87, -1.304, 15.5407, 0.09176, 'Referencia OMS 2007 (5–19 años)'), ('M', 88, -1.3228, 15.5608, 0.09213, 'Referencia OMS 2007 (5–19 años)'), ('M', 89, -1.3414, 15.5814, 0.09251, 'Referencia OMS 2007 (5–19 años)'), ('M', 90, -1.3596, 15.6023, 0.09289, 'Referencia OMS 2007 (5–19 años)'), ('M', 91, -1.3776, 15.6237, 0.09327, 'Referencia OMS 2007 (5–19 años)'), ('M', 92, -1.3953, 15.6455, 0.09366, 'Referencia OMS 2007 (5–19 años)'), ('M', 93, -1.4126, 15.6677, 0.09406, 'Referencia OMS 2007 (5–19 años)'), ('M', 94, -1.4297, 15.6903, 0.09445, 'Referencia OMS 2007 (5–19 años)'), ('M', 95, -1.4464, 15.7133, 0.09486, 'Referencia OMS 2007 (5–19 años)'), ('M', 96, -1.4629, 15.7368, 0.09526, 'Referencia OMS 2007 (5–19 años)'), ('M', 97, -1.479, 15.7606, 0.09567, 'Referencia OMS 2007 (5–19 años)'), ('M', 98, -1.4947, 15.7848, 0.09609, 'Referencia OMS 2007 (5–19 años)'), ('M', 99, -1.5101, 15.8094, 0.09651, 'Referencia OMS 2007 (5–19 años)'), ('M', 100, -1.5252, 15.8344, 0.09693, 'Referencia OMS 2007 (5–19 años)'), ('M', 101, -1.5399, 15.8597, 0.09735, 'Referencia OMS 2007 (5–19 años)'), ('M', 102, -1.5542, 15.8855, 0.09778, 'Referencia OMS 2007 (5–19 años)'), ('M', 103, -1.5681, 15.9116, 0.09821, 'Referencia OMS 2007 (5–19 años)'), ('M', 104, -1.5817, 15.9381, 0.09864, 'Referencia OMS 2007 (5–19 años)'), ('M', 105, -1.5948, 15.9651, 0.09907, 'Referencia OMS 2007 (5–19 años)'), ('M', 106, -1.6076, 15.9925, 0.09951, 'Referencia OMS 2007 (5–19 años)'), ('M', 107, -1.6199, 16.0205, 0.09994, 'Referencia OMS 2007 (5–19 años)'), ('M', 108, -1.6318, 16.049, 0.10038, 'Referencia OMS 2007 (5–19 años)'), ('M', 109, -1.6433, 16.0781, 0.10082, 'Referencia OMS 2007 (5–19 años)'), ('M', 110, -1.6544, 16.1078, 0.10126, 'Referencia OMS 2007 (5–19 años)'), ('M', 111, -1.6651, 16.1381, 0.1017, 'Referencia OMS 2007 (5–19 años)'), ('M', 112, -1.6753, 16.1692, 0.10214, 'Referencia OMS 2007 (5–19 años)'), ('M', 113, -1.6851, 16.2009, 0.10259, 'Referencia OMS 2007 (5–19 años)'), ('M', 114, -1.6944, 16.2333, 0.10303, 'Referencia OMS 2007 (5–19 años)'), ('M', 115, -1.7032, 16.2665, 0.10347, 'Referencia OMS 2007 (5–19 años)'), ('M', 116, -1.7116, 16.3004, 0.10391, 'Referencia OMS 2007 (5–19 años)'), ('M', 117, -1.7196, 16.3351, 0.10435, 'Referencia OMS 2007 (5–19 años)'), ('M', 118, -1.7271, 16.3704, 0.10478, 'Referencia OMS 2007 (5–19 años)'), ('M', 119, -1.7341, 16.4065, 0.10522, 'Referencia OMS 2007 (5–19 años)'), ('M', 120, -1.7407, 16.4433, 0.10566, 'Referencia OMS 2007 (5–19 años)'), ('M', 121, -1.7468, 16.4807, 0.10609, 'Referencia OMS 2007 (5–19 años)'), ('M', 122, -1.7525, 16.5189, 0.10652, 'Referencia OMS 2007 (5–19 años)'), ('M', 123, -1.7578, 16.5578, 0.10695, 'Referencia OMS 2007 (5–19 años)'), ('M', 124, -1.7626, 16.5974, 0.10738, 'Referencia OMS 2007 (5–19 años)'), ('M', 125, -1.767, 16.6376, 0.1078, 'Referencia OMS 2007 (5–19 años)'), ('M', 126, -1.771, 16.6786, 0.10823, 'Referencia OMS 2007 (5–19 años)'), ('M', 127, -1.7745, 16.7203, 0.10865, 'Referencia OMS 2007 (5–19 años)'), ('M', 128, -1.7777, 16.7628, 0.10906, 'Referencia OMS 2007 (5–19 años)'), ('M', 129, -1.7804, 16.8059, 0.10948, 'Referencia OMS 2007 (5–19 años)'), ('M', 130, -1.7828, 16.8497, 0.10989, 'Referencia OMS 2007 (5–19 años)'), ('M', 131, -1.7847, 16.8941, 0.1103, 'Referencia OMS 2007 (5–19 años)'), ('M', 132, -1.7862, 16.9392, 0.1107, 'Referencia OMS 2007 (5–19 años)'), ('M', 133, -1.7873, 16.985, 0.1111, 'Referencia OMS 2007 (5–19 años)'), ('M', 134, -1.7881, 17.0314, 0.1115, 'Referencia OMS 2007 (5–19 años)'), ('M', 135, -1.7884, 17.0784, 0.11189, 'Referencia OMS 2007 (5–19 años)'), ('M', 136, -1.7884, 17.1262, 0.11228, 'Referencia OMS 2007 (5–19 años)'), ('M', 137, -1.788, 17.1746, 0.11266, 'Referencia OMS 2007 (5–19 años)'), ('M', 138, -1.7873, 17.2236, 0.11304, 'Referencia OMS 2007 (5–19 años)'), ('M', 139, -1.7861, 17.2734, 0.11342, 'Referencia OMS 2007 (5–19 años)'), ('M', 140, -1.7846, 17.324, 0.11379, 'Referencia OMS 2007 (5–19 años)'), ('M', 141, -1.7828, 17.3752, 0.11415, 'Referencia OMS 2007 (5–19 años)'), ('M', 142, -1.7806, 17.4272, 0.11451, 'Referencia OMS 2007 (5–19 años)'), ('M', 143, -1.778, 17.4799, 0.11487, 'Referencia OMS 2007 (5–19 años)'), ('M', 144, -1.7751, 17.5334, 0.11522, 'Referencia OMS 2007 (5–19 años)'), ('M', 145, -1.7719, 17.5877, 0.11556, 'Referencia OMS 2007 (5–19 años)'), ('M', 146, -1.7684, 17.6427, 0.1159, 'Referencia OMS 2007 (5–19 años)'), ('M', 147, -1.7645, 17.6985, 0.11623, 'Referencia OMS 2007 (5–19 años)'), ('M', 148, -1.7604, 17.7551, 0.11656, 'Referencia OMS 2007 (5–19 años)'), ('M', 149, -1.7559, 17.8124, 0.11688, 'Referencia OMS 2007 (5–19 años)'), ('M', 150, -1.7511, 17.8704, 0.1172, 'Referencia OMS 2007 (5–19 años)'), ('M', 151, -1.7461, 17.9292, 0.11751, 'Referencia OMS 2007 (5–19 años)'), ('M', 152, -1.7408, 17.9887, 0.11781, 'Referencia OMS 2007 (5–19 años)'), ('M', 153, -1.7352, 18.0488, 0.11811, 'Referencia OMS 2007 (5–19 años)'), ('M', 154, -1.7293, 18.1096, 0.11841, 'Referencia OMS 2007 (5–19 años)'), ('M', 155, -1.7232, 18.171, 0.11869, 'Referencia OMS 2007 (5–19 años)'), ('M', 156, -1.7168, 18.233, 0.11898, 'Referencia OMS 2007 (5–19 años)'), ('M', 157, -1.7102, 18.2955, 0.11925, 'Referencia OMS 2007 (5–19 años)'), ('M', 158, -1.7033, 18.3586, 0.11952, 'Referencia OMS 2007 (5–19 años)'), ('M', 159, -1.6962, 18.4221, 0.11979, 'Referencia OMS 2007 (5–19 años)'), ('M', 160, -1.6888, 18.486, 0.12005, 'Referencia OMS 2007 (5–19 años)'), ('M', 161, -1.6811, 18.5502, 0.1203, 'Referencia OMS 2007 (5–19 años)'), ('M', 162, -1.6732, 18.6148, 0.12055, 'Referencia OMS 2007 (5–19 años)'), ('M', 163, -1.6651, 18.6795, 0.12079, 'Referencia OMS 2007 (5–19 años)'), ('M', 164, -1.6568, 18.7445, 0.12102, 'Referencia OMS 2007 (5–19 años)'), ('M', 165, -1.6482, 18.8095, 0.12125, 'Referencia OMS 2007 (5–19 años)'), ('M', 166, -1.6394, 18.8746, 0.12148, 'Referencia OMS 2007 (5–19 años)'), ('M', 167, -1.6304, 18.9398, 0.1217, 'Referencia OMS 2007 (5–19 años)'), ('M', 168, -1.6211, 19.005, 0.12191, 'Referencia OMS 2007 (5–19 años)'), ('M', 169, -1.6116, 19.0701, 0.12212, 'Referencia OMS 2007 (5–19 años)'), ('M', 170, -1.602, 19.1351, 0.12233, 'Referencia OMS 2007 (5–19 años)'), ('M', 171, -1.5921, 19.2, 0.12253, 'Referencia OMS 2007 (5–19 años)'), ('M', 172, -1.5821, 19.2648, 0.12272, 'Referencia OMS 2007 (5–19 años)'), ('M', 173, -1.5719, 19.3294, 0.12291, 'Referencia OMS 2007 (5–19 años)'), ('M', 174, -1.5615, 19.3937, 0.1231, 'Referencia OMS 2007 (5–19 años)'), ('M', 175, -1.551, 19.4578, 0.12328, 'Referencia OMS 2007 (5–19 años)'), ('M', 176, -1.5403, 19.5217, 0.12346, 'Referencia OMS 2007 (5–19 años)'), ('M', 177, -1.5294, 19.5853, 0.12363, 'Referencia OMS 2007 (5–19 años)'), ('M', 178, -1.5185, 19.6486, 0.1238, 'Referencia OMS 2007 (5–19 años)'), ('M', 179, -1.5074, 19.7117, 0.12396, 'Referencia OMS 2007 (5–19 años)'), ('M', 180, -1.4961, 19.7744, 0.12412, 'Referencia OMS 2007 (5–19 años)'), ('M', 181, -1.4848, 19.8367, 0.12428, 'Referencia OMS 2007 (5–19 años)'), ('M', 182, -1.4733, 19.8987, 0.12443, 'Referencia OMS 2007 (5–19 años)'), ('M', 183, -1.4617, 19.9603, 0.12458, 'Referencia OMS 2007 (5–19 años)'), ('M', 184, -1.45, 20.0215, 0.12473, 'Referencia OMS 2007 (5–19 años)'), ('M', 185, -1.4382, 20.0823, 0.12487, 'Referencia OMS 2007 (5–19 años)'), ('M', 186, -1.4263, 20.1427, 0.12501, 'Referencia OMS 2007 (5–19 años)'), ('M', 187, -1.4143, 20.2026, 0.12514, 'Referencia OMS 2007 (5–19 años)'), ('M', 188, -1.4022, 20.2621, 0.12528, 'Referencia OMS 2007 (5–19 años)'), ('M', 189, -1.39, 20.3211, 0.12541, 'Referencia OMS 2007 (5–19 años)'), ('M', 190, -1.3777, 20.3796, 0.12554, 'Referencia OMS 2007 (5–19 años)'), ('M', 191, -1.3653, 20.4376, 0.12567, 'Referencia OMS 2007 (5–19 años)'), ('M', 192, -1.3529, 20.4951, 0.12579, 'Referencia OMS 2007 (5–19 años)'), ('M', 193, -1.3403, 20.5521, 0.12591, 'Referencia OMS 2007 (5–19 años)'), ('M', 194, -1.3277, 20.6085, 0.12603, 'Referencia OMS 2007 (5–19 años)'), ('M', 195, -1.3149, 20.6644, 0.12615, 'Referencia OMS 2007 (5–19 años)'), ('M', 196, -1.3021, 20.7197, 0.12627, 'Referencia OMS 2007 (5–19 años)'), ('M', 197, -1.2892, 20.7745, 0.12638, 'Referencia OMS 2007 (5–19 años)'), ('M', 198, -1.2762, 20.8287, 0.1265, 'Referencia OMS 2007 (5–19 años)'), ('M', 199, -1.2631, 20.8824, 0.12661, 'Referencia OMS 2007 (5–19 años)'), ('M', 200, -1.2499, 20.9355, 0.12672, 'Referencia OMS 2007 (5–19 años)'), ('M', 201, -1.2366, 20.9881, 0.12683, 'Referencia OMS 2007 (5–19 años)'), ('M', 202, -1.2233, 21.04, 0.12694, 'Referencia OMS 2007 (5–19 años)'), ('M', 203, -1.2098, 21.0914, 0.12704, 'Referencia OMS 2007 (5–19 años)'), ('M', 204, -1.1962, 21.1423, 0.12715, 'Referencia OMS 2007 (5–19 años)'), ('M', 205, -1.1826, 21.1925, 0.12726, 'Referencia OMS 2007 (5–19 años)'), ('M', 206, -1.1688, 21.2423, 0.12736, 'Referencia OMS 2007 (5–19 años)'), ('M', 207, -1.155, 21.2914, 0.12746, 'Referencia OMS 2007 (5–19 años)'), ('M', 208, -1.141, 21.34, 0.12756, 'Referencia OMS 2007 (5–19 años)'), ('M', 209, -1.127, 21.388, 0.12767, 'Referencia OMS 2007 (5–19 años)'), ('M', 210, -1.1129, 21.4354, 0.12777, 'Referencia OMS 2007 (5–19 años)'), ('M', 211, -1.0986, 21.4822, 0.12787, 'Referencia OMS 2007 (5–19 años)'), ('M', 212, -1.0843, 21.5285, 0.12797, 'Referencia OMS 2007 (5–19 años)'), ('M', 213, -1.0699, 21.5742, 0.12807, 'Referencia OMS 2007 (5–19 años)'), ('M', 214, -1.0553, 21.6193, 0.12816, 'Referencia OMS 2007 (5–19 años)'), ('M', 215, -1.0407, 21.6638, 0.12826, 'Referencia OMS 2007 (5–19 años)'), ('M', 216, -1.026, 21.7077, 0.12836, 'Referencia OMS 2007 (5–19 años)'), ('M', 217, -1.0112, 21.751, 0.12845, 'Referencia OMS 2007 (5–19 años)'), ('M', 218, -0.9962, 21.7937, 0.12855, 'Referencia OMS 2007 (5–19 años)'), ('M', 219, -0.9812, 21.8358, 0.12864, 'Referencia OMS 2007 (5–19 años)'), ('M', 220, -0.9661, 21.8773, 0.12874, 'Referencia OMS 2007 (5–19 años)'), ('M', 221, -0.9509, 21.9182, 0.12883, 'Referencia OMS 2007 (5–19 años)'), ('M', 222, -0.9356, 21.9585, 0.12893, 'Referencia OMS 2007 (5–19 años)'), ('M', 223, -0.9202, 21.9982, 0.12902, 'Referencia OMS 2007 (5–19 años)'), ('M', 224, -0.9048, 22.0374, 0.12911, 'Referencia OMS 2007 (5–19 años)'), ('M', 225, -0.8892, 22.076, 0.1292, 'Referencia OMS 2007 (5–19 años)'), ('M', 226, -0.8735, 22.114, 0.1293, 'Referencia OMS 2007 (5–19 años)'), ('M', 227, -0.8578, 22.1514, 0.12939, 'Referencia OMS 2007 (5–19 años)'), ('M', 228, -0.8419, 22.1883, 0.12948, 'Referencia OMS 2007 (5–19 años)'), ('F', 0, -0.0631, 13.3363, 0.09272, 'Patrones OMS 2006 (0–5 años)'), ('F', 1, 0.3448, 14.5679, 0.09556, 'Patrones OMS 2006 (0–5 años)'), ('F', 2, 0.1749, 15.7679, 0.09371, 'Patrones OMS 2006 (0–5 años)'), ('F', 3, 0.0643, 16.3574, 0.09254, 'Patrones OMS 2006 (0–5 años)'), ('F', 4, -0.0191, 16.6703, 0.09166, 'Patrones OMS 2006 (0–5 años)'), ('F', 5, -0.0864, 16.8386, 0.09096, 'Patrones OMS 2006 (0–5 años)'), ('F', 6, -0.1429, 16.9083, 0.09036, 'Patrones OMS 2006 (0–5 años)'), ('F', 7, -0.1916, 16.902, 0.08984, 'Patrones OMS 2006 (0–5 años)'), ('F', 8, -0.2344, 16.8404, 0.08939, 'Patrones OMS 2006 (0–5 años)'), ('F', 9, -0.2725, 16.7406, 0.08898, 'Patrones OMS 2006 (0–5 años)'), ('F', 10, -0.3068, 16.6184, 0.08861, 'Patrones OMS 2006 (0–5 años)'), ('F', 11, -0.3381, 16.4875, 0.08828, 'Patrones OMS 2006 (0–5 años)'), ('F', 12, -0.3667, 16.3568, 0.08797, 'Patrones OMS 2006 (0–5 años)'), ('F', 13, -0.3932, 16.2311, 0.08768, 'Patrones OMS 2006 (0–5 años)'), ('F', 14, -0.4177, 16.1128, 0.08741, 'Patrones OMS 2006 (0–5 años)'), ('F', 15, -0.4407, 16.0028, 0.08716, 'Patrones OMS 2006 (0–5 años)'), ('F', 16, -0.4623, 15.9017, 0.08693, 'Patrones OMS 2006 (0–5 años)'), ('F', 17, -0.4825, 15.8096, 0.08671, 'Patrones OMS 2006 (0–5 años)'), ('F', 18, -0.5017, 15.7263, 0.0865, 'Patrones OMS 2006 (0–5 años)'), ('F', 19, -0.5199, 15.6517, 0.0863, 'Patrones OMS 2006 (0–5 años)'), ('F', 20, -0.5372, 15.5855, 0.08612, 'Patrones OMS 2006 (0–5 años)'), ('F', 21, -0.5537, 15.5278, 0.08594, 'Patrones OMS 2006 (0–5 años)'), ('F', 22, -0.5695, 15.4787, 0.08577, 'Patrones OMS 2006 (0–5 años)'), ('F', 23, -0.5846, 15.438, 0.0856, 'Patrones OMS 2006 (0–5 años)'), ('F', 24, -0.5684, 15.6881, 0.08454, 'Patrones OMS 2006 (0–5 años)'), ('F', 25, -0.5684, 15.659, 0.08452, 'Patrones OMS 2006 (0–5 años)'), ('F', 26, -0.5684, 15.6308, 0.08449, 'Patrones OMS 2006 (0–5 años)'), ('F', 27, -0.5684, 15.6037, 0.08446, 'Patrones OMS 2006 (0–5 años)'), ('F', 28, -0.5684, 15.5777, 0.08444, 'Patrones OMS 2006 (0–5 años)'), ('F', 29, -0.5684, 15.5523, 0.08443, 'Patrones OMS 2006 (0–5 años)'), ('F', 30, -0.5684, 15.5276, 0.08444, 'Patrones OMS 2006 (0–5 años)'), ('F', 31, -0.5684, 15.5034, 0.08448, 'Patrones OMS 2006 (0–5 años)'), ('F', 32, -0.5684, 15.4798, 0.08455, 'Patrones OMS 2006 (0–5 años)'), ('F', 33, -0.5684, 15.4572, 0.08467, 'Patrones OMS 2006 (0–5 años)'), ('F', 34, -0.5684, 15.4356, 0.08484, 'Patrones OMS 2006 (0–5 años)'), ('F', 35, -0.5684, 15.4155, 0.08506, 'Patrones OMS 2006 (0–5 años)'), ('F', 36, -0.5684, 15.3968, 0.08535, 'Patrones OMS 2006 (0–5 años)'), ('F', 37, -0.5684, 15.3796, 0.08569, 'Patrones OMS 2006 (0–5 años)'), ('F', 38, -0.5684, 15.3638, 0.08609, 'Patrones OMS 2006 (0–5 años)'), ('F', 39, -0.5684, 15.3493, 0.08654, 'Patrones OMS 2006 (0–5 años)'), ('F', 40, -0.5684, 15.3358, 0.08704, 'Patrones OMS 2006 (0–5 años)'), ('F', 41, -0.5684, 15.3233, 0.08757, 'Patrones OMS 2006 (0–5 años)'), ('F', 42, -0.5684, 15.3116, 0.08813, 'Patrones OMS 2006 (0–5 años)'), ('F', 43, -0.5684, 15.3007, 0.08872, 'Patrones OMS 2006 (0–5 años)'), ('F', 44, -0.5684, 15.2905, 0.08931, 'Patrones OMS 2006 (0–5 años)'), ('F', 45, -0.5684, 15.2814, 0.08991, 'Patrones OMS 2006 (0–5 años)'), ('F', 46, -0.5684, 15.2732, 0.09051, 'Patrones OMS 2006 (0–5 años)'), ('F', 47, -0.5684, 15.2661, 0.0911, 'Patrones OMS 2006 (0–5 años)'), ('F', 48, -0.5684, 15.2602, 0.09168, 'Patrones OMS 2006 (0–5 años)'), ('F', 49, -0.5684, 15.2556, 0.09227, 'Patrones OMS 2006 (0–5 años)'), ('F', 50, -0.5684, 15.2523, 0.09286, 'Patrones OMS 2006 (0–5 años)'), ('F', 51, -0.5684, 15.2503, 0.09345, 'Patrones OMS 2006 (0–5 años)'), ('F', 52, -0.5684, 15.2496, 0.09403, 'Patrones OMS 2006 (0–5 años)'), ('F', 53, -0.5684, 15.2502, 0.0946, 'Patrones OMS 2006 (0–5 años)'), ('F', 54, -0.5684, 15.2519, 0.09515, 'Patrones OMS 2006 (0–5 años)'), ('F', 55, -0.5684, 15.2544, 0.09568, 'Patrones OMS 2006 (0–5 años)'), ('F', 56, -0.5684, 15.2575, 0.09618, 'Patrones OMS 2006 (0–5 años)'), ('F', 57, -0.5684, 15.2612, 0.09665, 'Patrones OMS 2006 (0–5 años)'), ('F', 58, -0.5684, 15.2653, 0.09709, 'Patrones OMS 2006 (0–5 años)'), ('F', 59, -0.5684, 15.2698, 0.0975, 'Patrones OMS 2006 (0–5 años)'), ('F', 60, -0.5684, 15.2747, 0.09789, 'Patrones OMS 2006 (0–5 años)'), ('F', 61, -0.8886, 15.2441, 0.09692, 'Referencia OMS 2007 (5–19 años)'), ('F', 62, -0.9068, 15.2434, 0.09738, 'Referencia OMS 2007 (5–19 años)'), ('F', 63, -0.9248, 15.2433, 0.09783, 'Referencia OMS 2007 (5–19 años)'), ('F', 64, -0.9427, 15.2438, 0.09829, 'Referencia OMS 2007 (5–19 años)'), ('F', 65, -0.9605, 15.2448, 0.09875, 'Referencia OMS 2007 (5–19 años)'), ('F', 66, -0.978, 15.2464, 0.0992, 'Referencia OMS 2007 (5–19 años)'), ('F', 67, -0.9954, 15.2487, 0.09966, 'Referencia OMS 2007 (5–19 años)'), ('F', 68, -1.0126, 15.2516, 0.10012, 'Referencia OMS 2007 (5–19 años)'), ('F', 69, -1.0296, 15.2551, 0.10058, 'Referencia OMS 2007 (5–19 años)'), ('F', 70, -1.0464, 15.2592, 0.10104, 'Referencia OMS 2007 (5–19 años)'), ('F', 71, -1.063, 15.2641, 0.10149, 'Referencia OMS 2007 (5–19 años)'), ('F', 72, -1.0794, 15.2697, 0.10195, 'Referencia OMS 2007 (5–19 años)'), ('F', 73, -1.0956, 15.276, 0.10241, 'Referencia OMS 2007 (5–19 años)'), ('F', 74, -1.1115, 15.2831, 0.10287, 'Referencia OMS 2007 (5–19 años)'), ('F', 75, -1.1272, 15.2911, 0.10333, 'Referencia OMS 2007 (5–19 años)'), ('F', 76, -1.1427, 15.2998, 0.10379, 'Referencia OMS 2007 (5–19 años)'), ('F', 77, -1.1579, 15.3095, 0.10425, 'Referencia OMS 2007 (5–19 años)'), ('F', 78, -1.1728, 15.32, 0.10471, 'Referencia OMS 2007 (5–19 años)'), ('F', 79, -1.1875, 15.3314, 0.10517, 'Referencia OMS 2007 (5–19 años)'), ('F', 80, -1.2019, 15.3439, 0.10562, 'Referencia OMS 2007 (5–19 años)'), ('F', 81, -1.216, 15.3572, 0.10608, 'Referencia OMS 2007 (5–19 años)'), ('F', 82, -1.2298, 15.3717, 0.10654, 'Referencia OMS 2007 (5–19 años)'), ('F', 83, -1.2433, 15.3871, 0.107, 'Referencia OMS 2007 (5–19 años)'), ('F', 84, -1.2565, 15.4036, 0.10746, 'Referencia OMS 2007 (5–19 años)'), ('F', 85, -1.2693, 15.4211, 0.10792, 'Referencia OMS 2007 (5–19 años)'), ('F', 86, -1.2819, 15.4397, 0.10837, 'Referencia OMS 2007 (5–19 años)'), ('F', 87, -1.2941, 15.4593, 0.10883, 'Referencia OMS 2007 (5–19 años)'), ('F', 88, -1.306, 15.4798, 0.10929, 'Referencia OMS 2007 (5–19 años)'), ('F', 89, -1.3175, 15.5014, 0.10974, 'Referencia OMS 2007 (5–19 años)'), ('F', 90, -1.3287, 15.524, 0.1102, 'Referencia OMS 2007 (5–19 años)'), ('F', 91, -1.3395, 15.5476, 0.11065, 'Referencia OMS 2007 (5–19 años)'), ('F', 92, -1.3499, 15.5723, 0.1111, 'Referencia OMS 2007 (5–19 años)'), ('F', 93, -1.36, 15.5979, 0.11156, 'Referencia OMS 2007 (5–19 años)'), ('F', 94, -1.3697, 15.6246, 0.11201, 'Referencia OMS 2007 (5–19 años)'), ('F', 95, -1.379, 15.6523, 0.11246, 'Referencia OMS 2007 (5–19 años)'), ('F', 96, -1.388, 15.681, 0.11291, 'Referencia OMS 2007 (5–19 años)'), ('F', 97, -1.3966, 15.7107, 0.11335, 'Referencia OMS 2007 (5–19 años)'), ('F', 98, -1.4047, 15.7415, 0.1138, 'Referencia OMS 2007 (5–19 años)'), ('F', 99, -1.4125, 15.7732, 0.11424, 'Referencia OMS 2007 (5–19 años)'), ('F', 100, -1.4199, 15.8058, 0.11469, 'Referencia OMS 2007 (5–19 años)'), ('F', 101, -1.427, 15.8394, 0.11513, 'Referencia OMS 2007 (5–19 años)'), ('F', 102, -1.4336, 15.8738, 0.11557, 'Referencia OMS 2007 (5–19 años)'), ('F', 103, -1.4398, 15.909, 0.11601, 'Referencia OMS 2007 (5–19 años)'), ('F', 104, -1.4456, 15.9451, 0.11644, 'Referencia OMS 2007 (5–19 años)'), ('F', 105, -1.4511, 15.9818, 0.11688, 'Referencia OMS 2007 (5–19 años)'), ('F', 106, -1.4561, 16.0194, 0.11731, 'Referencia OMS 2007 (5–19 años)'), ('F', 107, -1.4607, 16.0575, 0.11774, 'Referencia OMS 2007 (5–19 años)'), ('F', 108, -1.465, 16.0964, 0.11816, 'Referencia OMS 2007 (5–19 años)'), ('F', 109, -1.4688, 16.1358, 0.11859, 'Referencia OMS 2007 (5–19 años)'), ('F', 110, -1.4723, 16.1759, 0.11901, 'Referencia OMS 2007 (5–19 años)'), ('F', 111, -1.4753, 16.2166, 0.11943, 'Referencia OMS 2007 (5–19 años)'), ('F', 112, -1.478, 16.258, 0.11985, 'Referencia OMS 2007 (5–19 años)'), ('F', 113, -1.4803, 16.2999, 0.12026, 'Referencia OMS 2007 (5–19 años)'), ('F', 114, -1.4823, 16.3425, 0.12067, 'Referencia OMS 2007 (5–19 años)'), ('F', 115, -1.4838, 16.3858, 0.12108, 'Referencia OMS 2007 (5–19 años)'), ('F', 116, -1.485, 16.4298, 0.12148, 'Referencia OMS 2007 (5–19 años)'), ('F', 117, -1.4859, 16.4746, 0.12188, 'Referencia OMS 2007 (5–19 años)'), ('F', 118, -1.4864, 16.52, 0.12228, 'Referencia OMS 2007 (5–19 años)'), ('F', 119, -1.4866, 16.5663, 0.12268, 'Referencia OMS 2007 (5–19 años)'), ('F', 120, -1.4864, 16.6133, 0.12307, 'Referencia OMS 2007 (5–19 años)'), ('F', 121, -1.4859, 16.6612, 0.12346, 'Referencia OMS 2007 (5–19 años)'), ('F', 122, -1.4851, 16.71, 0.12384, 'Referencia OMS 2007 (5–19 años)'), ('F', 123, -1.4839, 16.7595, 0.12422, 'Referencia OMS 2007 (5–19 años)'), ('F', 124, -1.4825, 16.81, 0.1246, 'Referencia OMS 2007 (5–19 años)'), ('F', 125, -1.4807, 16.8614, 0.12497, 'Referencia OMS 2007 (5–19 años)'), ('F', 126, -1.4787, 16.9136, 0.12534, 'Referencia OMS 2007 (5–19 años)'), ('F', 127, -1.4763, 16.9667, 0.12571, 'Referencia OMS 2007 (5–19 años)'), ('F', 128, -1.4737, 17.0208, 0.12607, 'Referencia OMS 2007 (5–19 años)'), ('F', 129, -1.4708, 17.0757, 0.12643, 'Referencia OMS 2007 (5–19 años)'), ('F', 130, -1.4677, 17.1316, 0.12678, 'Referencia OMS 2007 (5–19 años)'), ('F', 131, -1.4642, 17.1883, 0.12713, 'Referencia OMS 2007 (5–19 años)'), ('F', 132, -1.4606, 17.2459, 0.12748, 'Referencia OMS 2007 (5–19 años)'), ('F', 133, -1.4567, 17.3044, 0.12782, 'Referencia OMS 2007 (5–19 años)'), ('F', 134, -1.4526, 17.3637, 0.12816, 'Referencia OMS 2007 (5–19 años)'), ('F', 135, -1.4482, 17.4238, 0.12849, 'Referencia OMS 2007 (5–19 años)'), ('F', 136, -1.4436, 17.4847, 0.12882, 'Referencia OMS 2007 (5–19 años)'), ('F', 137, -1.4389, 17.5464, 0.12914, 'Referencia OMS 2007 (5–19 años)'), ('F', 138, -1.4339, 17.6088, 0.12946, 'Referencia OMS 2007 (5–19 años)'), ('F', 139, -1.4288, 17.6719, 0.12978, 'Referencia OMS 2007 (5–19 años)'), ('F', 140, -1.4235, 17.7357, 0.13009, 'Referencia OMS 2007 (5–19 años)'), ('F', 141, -1.418, 17.8001, 0.1304, 'Referencia OMS 2007 (5–19 años)'), ('F', 142, -1.4123, 17.8651, 0.1307, 'Referencia OMS 2007 (5–19 años)'), ('F', 143, -1.4065, 17.9306, 0.13099, 'Referencia OMS 2007 (5–19 años)'), ('F', 144, -1.4006, 17.9966, 0.13129, 'Referencia OMS 2007 (5–19 años)'), ('F', 145, -1.3945, 18.063, 0.13158, 'Referencia OMS 2007 (5–19 años)'), ('F', 146, -1.3883, 18.1297, 0.13186, 'Referencia OMS 2007 (5–19 años)'), ('F', 147, -1.3819, 18.1967, 0.13214, 'Referencia OMS 2007 (5–19 años)'), ('F', 148, -1.3755, 18.2639, 0.13241, 'Referencia OMS 2007 (5–19 años)'), ('F', 149, -1.3689, 18.3312, 0.13268, 'Referencia OMS 2007 (5–19 años)'), ('F', 150, -1.3621, 18.3986, 0.13295, 'Referencia OMS 2007 (5–19 años)'), ('F', 151, -1.3553, 18.466, 0.13321, 'Referencia OMS 2007 (5–19 años)'), ('F', 152, -1.3483, 18.5333, 0.13347, 'Referencia OMS 2007 (5–19 años)'), ('F', 153, -1.3413, 18.6006, 0.13372, 'Referencia OMS 2007 (5–19 años)'), ('F', 154, -1.3341, 18.6677, 0.13397, 'Referencia OMS 2007 (5–19 años)'), ('F', 155, -1.3269, 18.7346, 0.13421, 'Referencia OMS 2007 (5–19 años)'), ('F', 156, -1.3195, 18.8012, 0.13445, 'Referencia OMS 2007 (5–19 años)'), ('F', 157, -1.3121, 18.8675, 0.13469, 'Referencia OMS 2007 (5–19 años)'), ('F', 158, -1.3046, 18.9335, 0.13492, 'Referencia OMS 2007 (5–19 años)'), ('F', 159, -1.297, 18.9991, 0.13514, 'Referencia OMS 2007 (5–19 años)'), ('F', 160, -1.2894, 19.0642, 0.13537, 'Referencia OMS 2007 (5–19 años)'), ('F', 161, -1.2816, 19.1289, 0.13559, 'Referencia OMS 2007 (5–19 años)'), ('F', 162, -1.2739, 19.1931, 0.1358, 'Referencia OMS 2007 (5–19 años)'), ('F', 163, -1.2661, 19.2567, 0.13601, 'Referencia OMS 2007 (5–19 años)'), ('F', 164, -1.2583, 19.3197, 0.13622, 'Referencia OMS 2007 (5–19 años)'), ('F', 165, -1.2504, 19.382, 0.13642, 'Referencia OMS 2007 (5–19 años)'), ('F', 166, -1.2425, 19.4437, 0.13662, 'Referencia OMS 2007 (5–19 años)'), ('F', 167, -1.2345, 19.5045, 0.13681, 'Referencia OMS 2007 (5–19 años)'), ('F', 168, -1.2266, 19.5647, 0.137, 'Referencia OMS 2007 (5–19 años)'), ('F', 169, -1.2186, 19.624, 0.13719, 'Referencia OMS 2007 (5–19 años)'), ('F', 170, -1.2107, 19.6824, 0.13738, 'Referencia OMS 2007 (5–19 años)'), ('F', 171, -1.2027, 19.74, 0.13756, 'Referencia OMS 2007 (5–19 años)'), ('F', 172, -1.1947, 19.7966, 0.13774, 'Referencia OMS 2007 (5–19 años)'), ('F', 173, -1.1867, 19.8523, 0.13791, 'Referencia OMS 2007 (5–19 años)'), ('F', 174, -1.1788, 19.907, 0.13808, 'Referencia OMS 2007 (5–19 años)'), ('F', 175, -1.1708, 19.9607, 0.13825, 'Referencia OMS 2007 (5–19 años)'), ('F', 176, -1.1629, 20.0133, 0.13841, 'Referencia OMS 2007 (5–19 años)'), ('F', 177, -1.1549, 20.0648, 0.13858, 'Referencia OMS 2007 (5–19 años)'), ('F', 178, -1.147, 20.1152, 0.13873, 'Referencia OMS 2007 (5–19 años)'), ('F', 179, -1.139, 20.1644, 0.13889, 'Referencia OMS 2007 (5–19 años)'), ('F', 180, -1.1311, 20.2125, 0.13904, 'Referencia OMS 2007 (5–19 años)'), ('F', 181, -1.1232, 20.2595, 0.1392, 'Referencia OMS 2007 (5–19 años)'), ('F', 182, -1.1153, 20.3053, 0.13934, 'Referencia OMS 2007 (5–19 años)'), ('F', 183, -1.1074, 20.3499, 0.13949, 'Referencia OMS 2007 (5–19 años)'), ('F', 184, -1.0996, 20.3934, 0.13963, 'Referencia OMS 2007 (5–19 años)'), ('F', 185, -1.0917, 20.4357, 0.13977, 'Referencia OMS 2007 (5–19 años)'), ('F', 186, -1.0838, 20.4769, 0.13991, 'Referencia OMS 2007 (5–19 años)'), ('F', 187, -1.076, 20.517, 0.14005, 'Referencia OMS 2007 (5–19 años)'), ('F', 188, -1.0681, 20.556, 0.14018, 'Referencia OMS 2007 (5–19 años)'), ('F', 189, -1.0603, 20.5938, 0.14031, 'Referencia OMS 2007 (5–19 años)'), ('F', 190, -1.0525, 20.6306, 0.14044, 'Referencia OMS 2007 (5–19 años)'), ('F', 191, -1.0447, 20.6663, 0.14057, 'Referencia OMS 2007 (5–19 años)'), ('F', 192, -1.0368, 20.7008, 0.1407, 'Referencia OMS 2007 (5–19 años)'), ('F', 193, -1.029, 20.7344, 0.14082, 'Referencia OMS 2007 (5–19 años)'), ('F', 194, -1.0212, 20.7668, 0.14094, 'Referencia OMS 2007 (5–19 años)'), ('F', 195, -1.0134, 20.7982, 0.14106, 'Referencia OMS 2007 (5–19 años)'), ('F', 196, -1.0055, 20.8286, 0.14118, 'Referencia OMS 2007 (5–19 años)'), ('F', 197, -0.9977, 20.858, 0.1413, 'Referencia OMS 2007 (5–19 años)'), ('F', 198, -0.9898, 20.8863, 0.14142, 'Referencia OMS 2007 (5–19 años)'), ('F', 199, -0.9819, 20.9137, 0.14153, 'Referencia OMS 2007 (5–19 años)'), ('F', 200, -0.974, 20.9401, 0.14164, 'Referencia OMS 2007 (5–19 años)'), ('F', 201, -0.9661, 20.9656, 0.14176, 'Referencia OMS 2007 (5–19 años)'), ('F', 202, -0.9582, 20.9901, 0.14187, 'Referencia OMS 2007 (5–19 años)'), ('F', 203, -0.9503, 21.0138, 0.14198, 'Referencia OMS 2007 (5–19 años)'), ('F', 204, -0.9423, 21.0367, 0.14208, 'Referencia OMS 2007 (5–19 años)'), ('F', 205, -0.9344, 21.0587, 0.14219, 'Referencia OMS 2007 (5–19 años)'), ('F', 206, -0.9264, 21.0801, 0.1423, 'Referencia OMS 2007 (5–19 años)'), ('F', 207, -0.9184, 21.1007, 0.1424, 'Referencia OMS 2007 (5–19 años)'), ('F', 208, -0.9104, 21.1206, 0.1425, 'Referencia OMS 2007 (5–19 años)'), ('F', 209, -0.9024, 21.1399, 0.14261, 'Referencia OMS 2007 (5–19 años)'), ('F', 210, -0.8944, 21.1586, 0.14271, 'Referencia OMS 2007 (5–19 años)'), ('F', 211, -0.8863, 21.1768, 0.14281, 'Referencia OMS 2007 (5–19 años)'), ('F', 212, -0.8783, 21.1944, 0.14291, 'Referencia OMS 2007 (5–19 años)'), ('F', 213, -0.8703, 21.2116, 0.14301, 'Referencia OMS 2007 (5–19 años)'), ('F', 214, -0.8623, 21.2282, 0.14311, 'Referencia OMS 2007 (5–19 años)'), ('F', 215, -0.8542, 21.2444, 0.1432, 'Referencia OMS 2007 (5–19 años)'), ('F', 216, -0.8462, 21.2603, 0.1433, 'Referencia OMS 2007 (5–19 años)'), ('F', 217, -0.8382, 21.2757, 0.1434, 'Referencia OMS 2007 (5–19 años)'), ('F', 218, -0.8301, 21.2908, 0.14349, 'Referencia OMS 2007 (5–19 años)'), ('F', 219, -0.8221, 21.3055, 0.14359, 'Referencia OMS 2007 (5–19 años)'), ('F', 220, -0.814, 21.32, 0.14368, 'Referencia OMS 2007 (5–19 años)'), ('F', 221, -0.806, 21.3341, 0.14377, 'Referencia OMS 2007 (5–19 años)'), ('F', 222, -0.798, 21.348, 0.14386, 'Referencia OMS 2007 (5–19 años)'), ('F', 223, -0.7899, 21.3617, 0.14396, 'Referencia OMS 2007 (5–19 años)'), ('F', 224, -0.7819, 21.3752, 0.14405, 'Referencia OMS 2007 (5–19 años)'), ('F', 225, -0.7738, 21.3884, 0.14414, 'Referencia OMS 2007 (5–19 años)'), ('F', 226, -0.7658, 21.4014, 0.14423, 'Referencia OMS 2007 (5–19 años)'), ('F', 227, -0.7577, 21.4143, 0.14432, 'Referencia OMS 2007 (5–19 años)'), ('F', 228, -0.7496, 21.4269, 0.14441, 'Referencia OMS 2007 (5–19 años)')]


# ==============================================================================
# CREACIÓN DE TABLAS, CARGA DE DATA FIJA Y SINCRONIZACIÓN HISMINSA
# ==============================================================================


def obtener_modelos_en_orden(m):
    """Lista ordenada por dependencias FK para creación de esquema."""
    return [
        m.MaestroEstablecimiento,
        m.MaestroPersonal,
        m.CuentaUsuario,
        m.FaseEnfermedad,
        m.CurvaReferenciaCurso,
        m.GrupoClasificacion,
        m.CriterioClasificacion,
        m.Comorbilidad,
        m.CategoriaPoblacion,
        m.EsquemaHidratacion,
        m.PasoEsquemaHidratacion,
        m.ReferenciaPresionAnexo12,
        m.ReferenciaPresionTabla20,
        m.ReferenciaOmsImcLms,
        m.CorteClasificacionImc,
        m.ReglaPosologiaParacetamol,
        m.PresentacionParacetamol,
        m.MedicamentoContraindicado,
        m.IndicacionClinicaFija,
    ]


def crear_esquema_tablas(m):
    """
    Crea las tablas en BD usando el SchemaEditor nativo de Django sobre las entidades.
    Si una tabla (ej. MAESTRO_ESTABLECIMIENTO o MAESTRO_PERSONAL en HISMINSA) ya existe,
    la respeta sin intentar recrearla.
    """
    from django.db import connection

    existentes = set(connection.introspection.table_names())
    creadas = []
    with connection.schema_editor() as editor:
        for model in obtener_modelos_en_orden(m):
            tabla = model._meta.db_table
            if tabla not in existentes:
                editor.create_model(model)
                existentes.add(tabla)
                creadas.append(tabla)
    return creadas


def cargar_data_fija(m):
    """Carga idempotente de todas las tablas con data fija (no calculada)."""
    from django.db import transaction

    resumen = {}
    with transaction.atomic():
        for codigo, nombre, di, df, dur, rie, ind, orden in FASES_DATA:
            m.FaseEnfermedad.objects.update_or_create(
                codigo=codigo,
                defaults={
                    "nombre": nombre,
                    "dia_inicio_aprox": di,
                    "dia_fin_aprox": df,
                    "duracion_horas_texto": dur,
                    "riesgo_principal": rie,
                    "indicacion_vigilancia": ind,
                    "orden": orden,
                },
            )
        resumen["DENGUE_FASE_ENFERMEDAD"] = len(FASES_DATA)

        for dia, fase_id, temp, plt_idx in CURVA_REF_DATA:
            m.CurvaReferenciaCurso.objects.update_or_create(
                dia=dia,
                defaults={
                    "fase_id": fase_id,
                    "temperatura_ref": Decimal(str(temp)),
                    "plaquetas_indice_ref": Decimal(str(plt_idx)),
                },
            )
        resumen["DENGUE_CURVA_REFERENCIA_CURSO"] = len(CURVA_REF_DATA)

        for cod, nom, prio, preg, crit, lug, tpo, hosp, uci, bg, bd in GRUPOS_DATA:
            m.GrupoClasificacion.objects.update_or_create(
                codigo=cod,
                defaults={
                    "nombre": nom,
                    "prioridad": prio,
                    "pregunta_flujograma": preg,
                    "resumen_criterios": crit,
                    "lugar_atencion": lug,
                    "tiempo_atencion": tpo,
                    "requiere_hospitalizacion": hosp,
                    "requiere_uci": uci,
                    "color_hex_fondo": bg,
                    "color_hex_borde": bd,
                },
            )
        resumen["DENGUE_GRUPO_CLASIFICACION"] = len(GRUPOS_DATA)

        for cod, grp, tipo, etq, desc, auto, orden in CRITERIOS_DATA:
            m.CriterioClasificacion.objects.update_or_create(
                codigo=cod,
                defaults={
                    "grupo_id": grp,
                    "tipo_criterio": tipo,
                    "etiqueta_corta": etq,
                    "descripcion": desc,
                    "es_autodetectable": auto,
                    "orden": orden,
                    "activo": True,
                },
            )
        resumen["DENGUE_CRITERIO_CLASIFICACION"] = len(CRITERIOS_DATA)

        for cod, nom, grp, am, prec, orden in COMORB_DATA:
            m.Comorbilidad.objects.update_or_create(
                codigo=cod,
                defaults={
                    "nombre": nom,
                    "clasifica_minimo_grupo_id": grp,
                    "fuerza_esquema_am": am,
                    "precaucion_paracetamol": prec,
                    "orden": orden,
                    "activo": True,
                },
            )
        resumen["DENGUE_COMORBILIDAD"] = len(COMORB_DATA)

        for cod, nom, crit_edad, goteo, fg, dmin, dmax, fpi in POBLACIONES_DATA:
            m.CategoriaPoblacion.objects.update_or_create(
                codigo=cod,
                defaults={
                    "nombre": nom,
                    "criterio_edad_texto": crit_edad,
                    "tipo_goteo": goteo,
                    "factor_goteo_gtt_ml": fg,
                    "diuresis_min_ml_kg_h": Decimal(str(dmin)),
                    "diuresis_max_ml_kg_h": Decimal(str(dmax)),
                    "formula_peso_ideal_texto": fpi,
                },
            )
        resumen["DENGUE_CATEGORIA_POBLACION"] = len(POBLACIONES_DATA)

        for cod, grp, pob, via, sol, tope, max_rep, mej, no_mej, obs in ESQUEMAS_DATA:
            m.EsquemaHidratacion.objects.update_or_create(
                codigo=cod,
                defaults={
                    "grupo_id": grp,
                    "poblacion_id": pob,
                    "via": via,
                    "solucion_recomendada": sol,
                    "tope_volumen_24h_ml": tope,
                    "max_repeticiones_carga": max_rep,
                    "criterio_mejora": mej,
                    "conducta_si_no_mejora": no_mej,
                    "observaciones": obs,
                },
            )
        resumen["DENGUE_ESQUEMA_HIDRATACION"] = len(ESQUEMAS_DATA)

        m.PasoEsquemaHidratacion.objects.all().delete()
        pasos_objs = [
            m.PasoEsquemaHidratacion(
                esquema_id=esq,
                orden_paso=orden,
                tipo_paso=tipo,
                es_volumen_fijo=fijo,
                dosis_min=Decimal(str(dmin)) if dmin is not None else None,
                dosis_max=Decimal(str(dmax)) if dmax is not None else None,
                unidad_dosis=unidad,
                duracion_texto=dur,
                observacion=obs,
            )
            for esq, orden, tipo, fijo, dmin, dmax, unidad, dur, obs in PASOS_DATA
        ]
        m.PasoEsquemaHidratacion.objects.bulk_create(pasos_objs)
        resumen["DENGUE_PASO_HIDRATACION"] = len(pasos_objs)

        m.ReferenciaPresionAnexo12.objects.all().delete()
        a12_objs = [
            m.ReferenciaPresionAnexo12(
                sexo=sx,
                codigo_edad=ce,
                etiqueta_edad=etq,
                orden=orden,
                edad_dias_min=dmin,
                edad_dias_max=dmax,
                edad_anios_entero=y_ent,
                pas_min=Decimal(str(pas_min)),
                pad_min=Decimal(str(pad_min)),
                pas_med=Decimal(str(pas_med)),
                pad_med=Decimal(str(pad_med)),
                pas_max=Decimal(str(pas_max)),
                pad_max=Decimal(str(pad_max)),
                pam_min=Decimal(str(pam_min)),
                pam_med=Decimal(str(pam_med)),
                pam_max=Decimal(str(pam_max)),
            )
            for (
                sx, ce, etq, orden, dmin, dmax, y_ent,
                pas_min, pad_min, pas_med, pad_med, pas_max, pad_max,
                pam_min, pam_med, pam_max,
            ) in ANEXO12_DATA
        ]
        m.ReferenciaPresionAnexo12.objects.bulk_create(a12_objs)
        resumen["DENGUE_REF_PA_ANEXO12"] = len(a12_objs)

        m.ReferenciaPresionTabla20.objects.all().delete()
        t20_objs = [
            m.ReferenciaPresionTabla20(
                edad_anios=age,
                percentil_talla=pct,
                talla_cm=Decimal(str(h)),
                pas_p50=Decimal(str(pas50)),
                pas_p90=Decimal(str(pas90)),
                pas_p95=Decimal(str(pas95)),
                pas_p95_mas_12=Decimal(str(pasq)),
                pad_p50=Decimal(str(pad50)),
                pad_p90=Decimal(str(pad90)),
                pad_p95=Decimal(str(pad95)),
                pad_p95_mas_12=Decimal(str(padq)),
            )
            for (
                age, pct, h, pas50, pas90, pas95, pasq, pad50, pad90, pad95, padq
            ) in TABLA20_DATA
        ]
        m.ReferenciaPresionTabla20.objects.bulk_create(t20_objs)
        resumen["DENGUE_REF_PA_TABLA20"] = len(t20_objs)

        m.ReferenciaOmsImcLms.objects.all().delete()
        who_objs = [
            m.ReferenciaOmsImcLms(
                sexo=sx,
                mes_edad=mo,
                param_l=Decimal(str(lv)),
                param_m=Decimal(str(mv)),
                param_s=Decimal(str(sv)),
                fuente_oms=fuente,
            )
            for sx, mo, lv, mv, sv, fuente in WHO_BMI_LMS_DATA
        ]
        m.ReferenciaOmsImcLms.objects.bulk_create(who_objs, batch_size=250)
        resumen["DENGUE_REF_OMS_IMC_LMS"] = len(who_objs)

        for amb, cod, cat, vmin, vmax, sev, ideal, b1, orden in CORTES_IMC_DATA:
            m.CorteClasificacionImc.objects.update_or_create(
                ambito=amb,
                codigo=cod,
                defaults={
                    "categoria": cat,
                    "valor_min": Decimal(str(vmin)) if vmin is not None else None,
                    "valor_max": Decimal(str(vmax)) if vmax is not None else None,
                    "severidad": sev,
                    "usa_peso_ideal": ideal,
                    "es_factor_riesgo_b1": b1,
                    "orden": orden,
                },
            )
        resumen["DENGUE_CORTE_CLASIFICACION_IMC"] = len(CORTES_IMC_DATA)

        for cod, pob, dmin, dmax, xkg, interv, max24, tope, tope_u, nota in POSOLOGIA_PARACETAMOL_DATA:
            m.ReglaPosologiaParacetamol.objects.update_or_create(
                codigo=cod,
                defaults={
                    "poblacion": pob,
                    "dosis_min_mg_o_mgkg": Decimal(str(dmin)),
                    "dosis_max_mg_o_mgkg": Decimal(str(dmax)),
                    "es_por_kg": xkg,
                    "intervalo_horas_texto": interv,
                    "max_dosis_24h": max24,
                    "tope_diario_valor": Decimal(str(tope)),
                    "tope_diario_unidad": tope_u,
                    "nota_clinica": nota,
                },
            )
        resumen["DENGUE_POSOLOGIA_PARACETAMOL"] = len(POSOLOGIA_PARACETAMOL_DATA)

        for cod, nom, conc, tab, gml, mgg, pmin, nota, orden in PRESENTACIONES_PARACETAMOL_DATA:
            m.PresentacionParacetamol.objects.update_or_create(
                codigo=cod,
                defaults={
                    "nombre": nom,
                    "concentracion_mg_por_ml": Decimal(str(conc)) if conc is not None else None,
                    "mg_por_tableta": Decimal(str(tab)) if tab is not None else None,
                    "gotas_por_ml": gml,
                    "mg_por_gota": Decimal(str(mgg)) if mgg is not None else None,
                    "peso_minimo_recomendado_kg": Decimal(str(pmin)) if pmin is not None else None,
                    "nota_uso": nota,
                    "orden": orden,
                },
            )
        resumen["DENGUE_PRESENTACION_PARACETAMOL"] = len(PRESENTACIONES_PARACETAMOL_DATA)

        for cod, nom, todos, grp, niv, mot, orden in CONTRAINDICACIONES_DATA:
            m.MedicamentoContraindicado.objects.update_or_create(
                codigo=cod,
                defaults={
                    "nombre": nom,
                    "aplica_todos_grupos": todos,
                    "solo_grupo_especifico_id": grp,
                    "nivel_prohibicion": niv,
                    "motivo": mot,
                    "orden": orden,
                },
            )
        resumen["DENGUE_MEDICAMENTO_CONTRAINDICADO"] = len(CONTRAINDICACIONES_DATA)

        for cod, cat, grp, txt, orden in INDICACIONES_DATA:
            m.IndicacionClinicaFija.objects.update_or_create(
                codigo=cod,
                defaults={
                    "categoria": cat,
                    "grupo_aplica_id": grp,
                    "texto": txt,
                    "orden": orden,
                    "activo": True,
                },
            )
        resumen["DENGUE_INDICACION_CLINICA"] = len(INDICACIONES_DATA)

    return resumen


def crear_cuenta_admin(m) -> bool:
    """
    Crea o actualiza la cuenta 'admin' del sistema (DENGUE_CUENTA_USUARIO) y su
    superusuario de Django Admin. No depende de HISMINSA. Devuelve True si se creó.
    """
    from django.contrib.auth.hashers import make_password

    _, created_adm = m.CuentaUsuario.objects.update_or_create(
        username=ADMIN_SEED["username"],
        defaults={
            "tipo_usuario_login": m.CuentaUsuario.TipoUsuarioLogin.SISTEMA,
            "rol": m.CuentaUsuario.Rol.ADMIN,
            "password": make_password(ADMIN_SEED["password_prueba"]),
            "salt": ADMIN_SEED["salt"],
            "password_hash_sha256": ADMIN_SEED["hash_sha256"],
            "must_change_password": False,
            "activo": True,
            "intentos_fallidos": 0,
            "bloqueado_hasta": None,
            "creado_por": "sistema",
        },
    )

    # Sincronizar también el superusuario de Django Admin (/admin/) si existe auth_user
    try:
        from django.contrib.auth import get_user_model
        from django.db import connection

        if "auth_user" in connection.introspection.table_names():
            User = get_user_model()
            u_obj, _ = User.objects.get_or_create(
                username=ADMIN_SEED["username"],
                defaults={"is_staff": True, "is_superuser": True, "is_active": True},
            )
            u_obj.is_staff = True
            u_obj.is_superuser = True
            u_obj.is_active = True
            u_obj.set_password(ADMIN_SEED["password_prueba"])
            u_obj.save()
    except Exception:
        pass
    return created_adm


def sincronizar_credenciales_hisminsa(
    m,
    estrategia_usuario: str = "DNI",
    crear_admin: bool = True,
) -> dict[str, int]:
    """
    Genera cuentas en DENGUE_CUENTA_USUARIO uniendo MAESTRO_PERSONAL con
    MAESTRO_ESTABLECIMIENTO. La contraseña inicial siempre es Codigo_Unico
    (must_change_password=True).
    """
    from django.contrib.auth.hashers import make_password
    from django.db import transaction

    estrategia = estrategia_usuario.upper()
    if estrategia not in ("DNI", "COMPUESTO", "CODIGO_UNICO", "COLEGIATURA"):
        raise ValueError(f"Estrategia no soportada: {estrategia}")

    creadas = 0
    existentes = 0
    omitidas = 0

    with transaction.atomic():
        if crear_admin:
            if crear_cuenta_admin(m):
                creadas += 1
            else:
                existentes += 1

        if estrategia == "CODIGO_UNICO":
            # Opción institucional: una cuenta por cada establecimiento (usuario = clave inicial = Codigo_Unico)
            for est in m.MaestroEstablecimiento.objects.all():
                uname = est.codigo_unico.strip()
                if m.CuentaUsuario.objects.filter(username=uname).exists():
                    existentes += 1
                    continue
                cta = m.CuentaUsuario(
                    username=uname,
                    tipo_usuario_login=m.CuentaUsuario.TipoUsuarioLogin.CODIGO_UNICO,
                    personal=None,
                    establecimiento=est,
                    rol=m.CuentaUsuario.Rol.USUARIO,
                    activo=True,
                    creado_por="hisminsa_sync",
                )
                cta.set_initial_password_from_establecimiento()
                cta.save()
                creadas += 1
        else:
            # Unión directa MAESTRO_PERSONAL JOIN MAESTRO_HIS_ESTABLECIMIENTO por Id_Establecimiento
            qs = m.MaestroPersonal.objects.select_related("establecimiento").filter(
                establecimiento__isnull=False,
                fecha_baja__isnull=True,
            )
            for p in qs:
                cod_eess = p.establecimiento.codigo_unico.strip()
                dni = (p.numero_documento or "").strip()
                if not cod_eess or not dni:
                    omitidas += 1
                    continue

                if estrategia == "DNI":
                    uname = dni
                elif estrategia == "COMPUESTO":
                    uname = f"{cod_eess}_{dni}"
                else:  # COLEGIATURA
                    col = (p.numero_colegiatura or "").strip()
                    uname = col if col else f"{p.id_personal}"

                if m.CuentaUsuario.objects.filter(username=uname).exists():
                    existentes += 1
                    continue

                cta = m.CuentaUsuario(
                    username=uname,
                    tipo_usuario_login=estrategia,
                    personal=p,
                    establecimiento=p.establecimiento,
                    rol=m.CuentaUsuario.Rol.USUARIO,
                    activo=True,
                    creado_por="hisminsa_sync",
                )
                cta.set_initial_password_from_establecimiento()
                cta.save()
                creadas += 1

    return {"creadas": creadas, "ya_existentes": existentes, "omitidas": omitidas}


def ejecutar_todo(
    estrategia_usuario: str = "DNI",
    app_label: str | None = None,
    solo_esquema: bool = False,
    solo_seed: bool = False,
    solo_credenciales: bool = False,
):
    m = inicializar_django(app_label=app_label)
    resultado = {}
    if not solo_seed and not solo_credenciales:
        resultado["tablas_creadas"] = crear_esquema_tablas(m)
    if not solo_esquema and not solo_credenciales:
        resultado["data_fija"] = cargar_data_fija(m)
    if not solo_esquema and not solo_seed:
        resultado["credenciales"] = sincronizar_credenciales_hisminsa(
            m, estrategia_usuario=estrategia_usuario
        )
    return resultado


if __name__ == "__main__":
    parser = argparse.ArgumentParser(
        description="Crea esquema y carga data fija Dengue NTS 211 sobre Django Entities."
    )
    parser.add_argument(
        "--app-label",
        default=None,
        help="Nombre de la app Django donde reside models.py (opcional en modo standalone).",
    )
    parser.add_argument(
        "--estrategia",
        choices=["DNI", "COMPUESTO", "CODIGO_UNICO", "COLEGIATURA"],
        default="DNI",
        help="Campo usado como username (la clave inicial siempre es Codigo_Unico).",
    )
    parser.add_argument("--solo-esquema", action="store_true")
    parser.add_argument("--solo-seed", action="store_true")
    parser.add_argument("--solo-credenciales", action="store_true")
    args = parser.parse_args()

    out = ejecutar_todo(
        estrategia_usuario=args.estrategia,
        app_label=args.app_label,
        solo_esquema=args.solo_esquema,
        solo_seed=args.solo_seed,
        solo_credenciales=args.solo_credenciales,
    )
    print("Proceso completado:")
    for k, v in out.items():
        print(f"  - {k}: {v}")
