"""
Comando Django: python manage.py seed_vademecum

Carga los medicamentos base del Vademécum del Dengue según la
NTS N.° 211-MINSA/DGIESP-2024, el flujograma clínico y el consenso
de buenas prácticas. Los registros tienen origen='NTS' y no pueden
eliminarse desde la API (solo desactivarse).

Flags:
  --reset   Elimina todos los registros NTS antes de re-sembrar.
            Usar cuando se modifica la estructura de los datos semilla.
  --limpiar-custom  Elimina también los registros CUSTOM.
"""

from django.core.management.base import BaseCommand

from dengue.models import VademecumMedicamento as VM

INDICADO      = VM.TipoUso.INDICADO
CONTRAINDICADO = VM.TipoUso.CONTRAINDICADO
PRECAUCION    = VM.TipoUso.PRECAUCION
NTS           = VM.Origen.NTS

ORAL     = VM.Via.ORAL
IV       = VM.Via.IV
IM       = VM.Via.IM
MULTIPLE = VM.Via.MULTIPLE

# ---------------------------------------------------------------------------
# Cada tupla:
# (nombre, principio_activo, tipo_uso, via,
#  indicacion, dosis_descripcion,
#  contraindicaciones_texto, precauciones_texto, orden)
#
# grupo_id=None y poblacion_id=None → aplica a todos.
# La calculadora JS se activa por coincidencia en principio_activo (ver app.js).
# ---------------------------------------------------------------------------

SEED_DATA = [
    # =========================================================================
    # INDICADOS — Antipirético / analgésico
    # =========================================================================
    (
        "Paracetamol (oral)",
        "Paracetamol",
        INDICADO, ORAL,
        "Antipirético y analgésico de elección para el manejo de fiebre y dolor en todos los "
        "grupos clínicos del dengue (adultos, niños y gestantes). Solo se administra si hay fiebre; "
        "no de forma preventiva. Preferir medios físicos (baño con agua tibia 2 °C menos que la "
        "temperatura, 10-15 minutos) antes de dar el antipirético.",
        "Adultos: 500–1000 mg VO cada 6–8 h. Máximo 4 g/día.\n"
        "Niños: 10–15 mg/kg/dosis VO cada 4–6 h. Máximo 5 dosis en 24 h y 75 mg/kg/día.\n"
        "Neonatos 28–32 sem: 10–12 mg/kg/dosis c/6–8 h, máx 40 mg/kg/día.\n"
        "Neonatos 33–37 sem o <10 días: 10–15 mg/kg/dosis c/6 h, máx 60 mg/kg/día.\n"
        "Neonatos ≥10 días: 10–15 mg/kg/dosis c/6–8 h, máx 75 mg/kg/día.\n"
        "Presentaciones: tabletas 500 mg · jarabe 120 mg/5 mL · gotas 100 mg/mL.",
        "Hepatopatía grave. Hipersensibilidad conocida.",
        "Reducir dosis máxima a 2 g/día en hepatopatía leve-moderada (comorbilidad HEP) o ERC. "
        "No superar 4 g/día sumando todos los productos con paracetamol.",
        10,
    ),
    (
        "Paracetamol endovenoso",
        "Paracetamol IV",
        INDICADO, IV,
        "Uso cuando no es posible la vía oral (vómitos persistentes o intolerancia oral). "
        "Al tolerar la vía oral, pasar a paracetamol oral. "
        "Fuente: ficha técnica AEMPS (la NTS 211 solo describe la vía oral).",
        "Frasco 1000 mg/100 mL (10 mg/mL). Verificar SIEMPRE que el frasco diga 1000 mg/100 mL.\n"
        "≤10 kg: 7,5 mg/kg/dosis (máx 30 mg/kg/día). Extraer con jeringa; NO colgar el frasco.\n"
        ">10–33 kg: 15 mg/kg/dosis (máx 60 mg/kg/día, sin pasar de 2 g).\n"
        ">33–50 kg: 15 mg/kg/dosis (máx 60 mg/kg/día, sin pasar de 3 g).\n"
        ">50 kg: 1 g/dosis (100 mL). Máx 4 g/día; 3 g/día si hay riesgo hepático.\n"
        "Intervalo mínimo 4 h. No más de 4 dosis en 24 h. Infundir en 15 minutos.",
        "Insuficiencia hepatocelular grave. Hipersensibilidad.",
        "Revisar etiqueta del frasco antes de administrar. En ≤10 kg extraer dosis con jeringa y "
        "diluir 1:10 con ClNa 0,9 % o dextrosa 5 %. En adultos con hepatopatía, alcoholismo, "
        "desnutrición o deshidratación no pasar de 3 g/día. Sumar el paracetamol oral y EV para "
        "no superar el máximo diario.",
        11,
    ),

    # =========================================================================
    # INDICADOS — Hidratación oral
    # =========================================================================
    (
        "Sales de Rehidratación Oral (SRO)",
        "Sales de rehidratación oral OMS",
        INDICADO, ORAL,
        "Hidratación oral de elección en el dengue sin señales de alarma (Grupo A) y como "
        "complemento en Grupo B1 mientras se evalúa la necesidad de hidratación IV. "
        "Meta: >2 L/día en adultos (>50 mL/kg/día en niños). Si no tolera la vía oral, "
        "escalar a hidratación IV.",
        "Adultos: 2–3 L/día en volúmenes fraccionados.\n"
        "Niños Grupo A: 50–100 mL/kg en 4 h (fase de rehidratación), luego mantenimiento.\n"
        "Grupo B1: según tolerancia. Monitorear diuresis (meta 1–3 mL/kg/h).",
        "Vómitos incoercibles que impidan la vía oral.",
        "Si el paciente no tolera la vía oral, considerar hidratación EV.",
        20,
    ),

    # =========================================================================
    # INDICADOS — Hidratación EV (cristaloides isotónicos)
    # =========================================================================
    (
        "Lactato de Ringer / Cloruro de sodio 0,9 %",
        "Lactato de Ringer / Cloruro de sodio 0,9 %",
        INDICADO, IV,
        "Soluciones cristaloides isotónicas para hidratación EV: mantenimiento en Grupo B1 "
        "si no tolera la vía oral; carga en Grupo B2 (signos de alarma); bolos en Grupo C "
        "(choque). Se prefieren soluciones balanceadas como Lactato de Ringer.",
        "B1 mantenimiento: adultos 2–4 mL/kg/h; niños 2–3 mL/kg/h.\n"
        "B2 carga inicial: adulto y gestante 10 mL/kg en 1 h; niño 5–7 mL/kg en 1 h; "
        "adulto mayor o comorbilidad 5 mL/kg en 1 h.\n"
        "C bolo inicial: adulto y niño 20 mL/kg en 15–30 min; gestante 10 mL/kg en 15–30 min; "
        "adulto mayor o comorbilidad 250 mL en 15–30 min.\n"
        "El descenso escalonado completo se calcula en Manejo Dengue.",
        "",
        "Vigilar sobrecarga de volumen (insuficiencia cardiaca o renal, adulto mayor, gestante, "
        "niño). En ERC, evaluar el Lactato de Ringer por su contenido de potasio. Grandes "
        "volúmenes de ClNa 0,9 % causan hipercloremia; al corregirla usar Lactato de Ringer. "
        "No usar soluciones hipotónicas para reanimar.",
        30,
    ),

    # =========================================================================
    # INDICADOS — Uso específico (grupos B2/C)
    # =========================================================================
    (
        "Insulina regular (cristalina)",
        "Insulina regular",
        INDICADO, IV,
        "Hiperglucemia en el paciente con dengue (aun sin diabetes conocida). También en "
        "hiperpotasemia grave, junto con gluconato de calcio y bicarbonato de sodio.",
        "Hiperglucemia: 0,1 U/kg/h por infusión intravenosa.\n"
        "Hiperpotasemia: 10 U IV seguidas de dextrosa al 10 %.",
        "",
        "La hiperglucemia produce diuresis osmótica que agrava el choque y puede aparentar "
        "buena diuresis. Control estricto de glucosa.",
        40,
    ),
    (
        "Dextrosa al 10 %",
        "Dextrosa 10 %",
        INDICADO, IV,
        "Hipoglucemia (por ayuno prolongado, especialmente en niños; diabéticos con "
        "hipoglucemiantes orales; insuficiencia hepática grave). Tras la insulina en "
        "hiperpotasemia.",
        "Bolo: 2 mL/kg de dextrosa al 10 %. Luego mantener glucosa con solución isotónica "
        "a dosis de mantenimiento (Holliday-Segar) y evaluar alimentación enteral.",
        "",
        "Control diario de la glucosa capilar.",
        41,
    ),
    (
        "Oxígeno suplementario",
        "Oxígeno",
        INDICADO, MULTIPLE,
        "Sobrecarga de volumen con dificultad respiratoria en dengue grave (Grupo C).",
        "Iniciar a 2–3 L/min por cánula nasal. Considerar asistencia ventilatoria si lo amerita.",
        "",
        "Monitorizar saturación de oxígeno. Ajustar según respuesta clínica.",
        42,
    ),

    # =========================================================================
    # PRECAUCIÓN — Uso restringido o con vigilancia estrecha
    # =========================================================================
    (
        "Transfusión de plaquetas",
        "Concentrado plaquetario",
        PRECAUCION, IV,
        "Solo indicada en casos específicos: recuento <20,000/μL con sangrado activo "
        "significativo, o <5,000–10,000/μL como profilaxis en pacientes de alto riesgo. "
        "No transfundir profilácticamente por trombocitopenia aislada sin sangrado.",
        "Según indicación médica estricta y disponibilidad de banco de sangre.",
        "No usar de forma rutinaria ni profiláctica.",
        "Las plaquetas ascienden espontáneamente en la fase de recuperación. "
        "Transfusiones innecesarias aumentan la carga de volumen.",
        50,
    ),
    (
        "Plasma fresco congelado (PFC)",
        "Plasma fresco congelado",
        PRECAUCION, IV,
        "Puede considerarse en dengue grave (Grupo C) con evidencia de CID y sangrado activo "
        "con déficit de factores de coagulación documentado.",
        "Según indicación médica y protocolos de transfusión.",
        "No usar de forma rutinaria ni profiláctica.",
        "Solo en contexto de sangrado masivo con alteración de coagulación documentada.",
        51,
    ),
    (
        "Ondansetrón",
        "Ondansetrón clorhidrato",
        PRECAUCION, MULTIPLE,
        "Antiemético para controlar vómitos persistentes que impidan la hidratación oral.",
        "Adultos: 4–8 mg EV/oral cada 8 h (máx 32 mg/día).\n"
        "Niños: 0,15 mg/kg/dosis (máx 4 mg/dosis).",
        "Prolongación del intervalo QT. Hipersensibilidad.",
        "Monitorizar intervalo QT en pacientes con cardiopatía de base. "
        "Evitar combinación con otros fármacos que prolonguen el QT.",
        52,
    ),
    (
        "Ranitidina / Omeprazol (protección gástrica)",
        "Ranitidina / Omeprazol",
        PRECAUCION, ORAL,
        "Gastroprotección en pacientes con dengue que presenten náuseas, epigastralgia "
        "o factores de riesgo de sangrado gastrointestinal.",
        "Omeprazol 20 mg/día o ranitidina 150 mg c/12 h. Ajustar según contexto.",
        "",
        "No sustituye al manejo del dengue. Evaluar necesidad real antes de prescribir.",
        53,
    ),

    # =========================================================================
    # CONTRAINDICADOS — Todos los grupos
    # =========================================================================
    (
        "AINE: ibuprofeno, diclofenaco, naproxeno y similares",
        "Antiinflamatorios no esteroideos (AINE)",
        CONTRAINDICADO, MULTIPLE,
        "Por cualquier vía (IV, IM, oral, rectal): aumentan el riesgo de sangrado digestivo "
        "y la elevación de transaminasas. Contraindicados en TODOS los grupos del dengue.",
        "",
        "Contraindicado en todos los grupos. Riesgo de hemorragia gastrointestinal grave.",
        "",
        1,
    ),
    (
        "Ácido acetilsalicílico (Aspirina)",
        "Ácido acetilsalicílico",
        CONTRAINDICADO, MULTIPLE,
        "Por cualquier vía. Alto riesgo de hemorragia en contexto de trombocitopenia. "
        "En la gestante que lo recibe para prevenir preeclampsia, evaluar suspenderlo.",
        "",
        "Contraindicado en todos los grupos.",
        "",
        2,
    ),
    (
        "Metamizol (Dipirona)",
        "Metamizol magnésico / sódico",
        CONTRAINDICADO, MULTIPLE,
        "Contraindicado para el dolor o la fiebre. Puede producir agranulocitosis y "
        "trombocitopenia, empeorando el cuadro hematológico.",
        "",
        "Contraindicado en todos los grupos.",
        "",
        3,
    ),
    (
        "Corticosteroides sistémicos",
        "Corticosteroides (dexametasona, prednisona, hidrocortisona)",
        CONTRAINDICADO, MULTIPLE,
        "En ninguna presentación ni dosis: no evitan el choque, el sangrado ni la "
        "plaquetopenia, ni aceleran la recuperación de plaquetas.",
        "",
        "Contraindicado en todos los grupos según NTS 211.",
        "Se permite continuar con la dosis habitual si el paciente los usa previamente "
        "por otra patología crónica, bajo criterio médico y monitorización estricta.",
        4,
    ),
    (
        "Inyecciones intramusculares",
        "Vía intramuscular (técnica)",
        CONTRAINDICADO, IM,
        "Son un factor de riesgo de hemorragia grave. Evitar toda inyección intramuscular "
        "durante la fase aguda del dengue.",
        "",
        "Contraindicado en todos los grupos.",
        "",
        5,
    ),
    (
        "Antieméticos, antiálgicos y diuréticos (uso en Grupo B2)",
        "Antieméticos / antiálgicos / diuréticos",
        CONTRAINDICADO, MULTIPLE,
        "Pueden agravar la depleción de volumen en la fase crítica (Grupo B2). "
        "No usar de forma rutinaria en dengue con signos de alarma.",
        "",
        "Contraindicado como uso rutinario en Grupo B2.",
        "",
        6,
    ),
    (
        "Heparina y anticoagulantes",
        "Heparina / anticoagulantes",
        CONTRAINDICADO, MULTIPLE,
        "La anticoagulación no tiene evidencia de beneficio en la CID asociada al dengue "
        "y aumenta el riesgo de hemorragia. Los anticoagulantes y antiagregantes de uso "
        "habitual deben evaluarse con el médico tratante para decidir si se continúan, "
        "se suspenden o se sustituyen.",
        "",
        "Contraindicado en dengue.",
        "",
        7,
    ),
    (
        "Transfusión profiláctica de plaquetas",
        "Concentrado plaquetario (uso profiláctico)",
        CONTRAINDICADO, IV,
        "No se indica transfusión profiláctica de plaquetas por el recuento bajo, "
        "con o sin sangrado leve. Las plaquetas se recuperan espontáneamente.",
        "",
        "Contraindicado como profilaxis.",
        "",
        8,
    ),
    (
        "Soluciones hipotónicas para reanimar",
        "Soluciones hipotónicas (dextrosa 5 %, solución salina 0,45 %)",
        CONTRAINDICADO, IV,
        "Causan hiponatremia y empeoran la sobrecarga. No usar para la reanimación "
        "ni para la carga de volumen en dengue.",
        "",
        "Contraindicado como solución de reanimación.",
        "",
        9,
    ),
    (
        "Antibióticos (uso empírico sin infección bacteriana)",
        "Antibióticos (clase)",
        CONTRAINDICADO, MULTIPLE,
        "El dengue es una enfermedad viral. El uso empírico de antibióticos no está "
        "indicado y favorece resistencia bacteriana. Solo si hay infección bacteriana "
        "agregada demostrada o altamente sospechada, según el PNUME.",
        "",
        "No indicado de forma empírica.",
        "",
        10,
    ),
]


class Command(BaseCommand):
    help = "Carga los medicamentos base del Vademécum del Dengue (NTS 211). Idempotente."

    def add_arguments(self, parser):
        parser.add_argument(
            "--reset",
            action="store_true",
            help="Elimina los registros NTS antes de re-sembrar (usar al actualizar la estructura).",
        )
        parser.add_argument(
            "--limpiar-custom",
            action="store_true",
            help="Elimina también los registros CUSTOM. USAR CON PRECAUCIÓN.",
        )

    def handle(self, *args, **options):
        if options["reset"]:
            eliminados, _ = VM.objects.filter(origen=VM.Origen.NTS).delete()
            self.stdout.write(self.style.WARNING(f"Eliminados {eliminados} registros NTS."))

        if options["limpiar_custom"]:
            eliminados, _ = VM.objects.filter(origen=VM.Origen.CUSTOM).delete()
            self.stdout.write(self.style.WARNING(f"Eliminados {eliminados} registros CUSTOM."))

        creados = 0
        actualizados = 0

        for (
            nombre, principio_activo, tipo_uso, via,
            indicacion, dosis_descripcion,
            contraindicaciones_texto, precauciones_texto,
            orden,
        ) in SEED_DATA:
            obj, created = VM.objects.update_or_create(
                nombre=nombre,
                principio_activo=principio_activo,
                grupo_id=None,
                poblacion_id=None,
                defaults={
                    "origen": NTS,
                    "tipo_uso": tipo_uso,
                    "via": via,
                    "fase_id": None,
                    "indicacion": indicacion,
                    "dosis_descripcion": dosis_descripcion,
                    "contraindicaciones_texto": contraindicaciones_texto,
                    "precauciones_texto": precauciones_texto,
                    "activo": True,
                    "orden": orden,
                    "modificado_por": "seed_vademecum",
                },
            )
            if created:
                creados += 1
            else:
                actualizados += 1

        self.stdout.write(
            self.style.SUCCESS(
                f"Vademécum NTS: {creados} creados, {actualizados} actualizados. "
                f"Total en BD: {VM.objects.count()} medicamentos "
                f"({VM.objects.filter(origen='NTS').count()} NTS, "
                f"{VM.objects.filter(origen='CUSTOM').count()} CUSTOM)."
            )
        )
