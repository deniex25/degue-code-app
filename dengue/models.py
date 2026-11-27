"""
Modelos Django (Django Entities) para la Guía de Atención del Dengue
según la NTS N.° 211-MINSA/DGIESP-2024, el Flujograma clínico y el prototipo HTML.

Alcance estricto:
  1. Integración con tablas maestras de HISMINSA (MAESTRO_ESTABLECIMIENTO y MAESTRO_PERSONAL)
     para la gestión de credenciales (usando Codigo_Unico como contraseña inicial).
  2. Tablas maestras, paramétricas y de referencia clínica con DATA FIJA (no calculada).
     No se almacenan valores calculados en tiempo real por atención ni datos de pacientes.
"""

import hashlib
import secrets
from django.contrib.auth.hashers import check_password, make_password
from django.db import models
from django.utils import timezone


# ==============================================================================
# 1. INTEGRACIÓN HISMINSA Y CREDENCIALES DE ACCESO
# ==============================================================================


class MaestroEstablecimiento(models.Model):
    """Tabla maestra de establecimientos de salud (IPRESS / RENAES - MAESTRO_HIS_ESTABLECIMIENTO)."""

    id_establecimiento = models.IntegerField(
        primary_key=True,
        db_column="Id_Establecimiento",
        verbose_name="ID Establecimiento",
    )
    nombre_establecimiento = models.CharField(
        max_length=200,
        db_column="Nombre_Establecimiento",
        verbose_name="Nombre del Establecimiento",
    )
    ubigueo_establecimiento = models.CharField(
        max_length=10,
        null=True,
        blank=True,
        db_column="Ubigueo_Establecimiento",
    )
    codigo_disa = models.CharField(
        max_length=10,
        null=True,
        blank=True,
        db_column="Codigo_Disa",
    )
    disa = models.CharField(
        max_length=150,
        null=True,
        blank=True,
        db_column="Disa",
    )
    codigo_red = models.CharField(
        max_length=10,
        null=True,
        blank=True,
        db_column="Codigo_Red",
    )
    red = models.CharField(
        max_length=150,
        null=True,
        blank=True,
        db_column="Red",
    )
    codigo_microred = models.CharField(
        max_length=10,
        null=True,
        blank=True,
        db_column="Codigo_MicroRed",
    )
    microred = models.CharField(
        max_length=150,
        null=True,
        blank=True,
        db_column="MicroRed",
    )
    codigo_unico = models.CharField(
        max_length=20,
        db_index=True,
        db_column="Codigo_Unico",
        verbose_name="Código Único (RENAES/RENIPRESS)",
        help_text="Valor utilizado como contraseña inicial del personal asignado.",
    )
    codigo_sector = models.CharField(
        max_length=10,
        null=True,
        blank=True,
        db_column="Codigo_Sector",
    )
    descripcion_sector = models.CharField(
        max_length=120,
        null=True,
        blank=True,
        db_column="Descripcion_Sector",
    )
    departamento = models.CharField(
        max_length=80,
        null=True,
        blank=True,
        db_column="Departamento",
    )
    provincia = models.CharField(
        max_length=80,
        null=True,
        blank=True,
        db_column="Provincia",
    )
    distrito = models.CharField(
        max_length=80,
        null=True,
        blank=True,
        db_column="Distrito",
    )
    categoria_establecimiento = models.CharField(
        max_length=20,
        null=True,
        blank=True,
        db_column="Categoria_Establecimiento",
    )

    class Meta:
        db_table = "MAESTRO_HIS_ESTABLECIMIENTO"
        verbose_name = "Establecimiento HISMINSA"
        verbose_name_plural = "Establecimientos HISMINSA"
        ordering = ["nombre_establecimiento"]

    def __str__(self):
        return f"{self.codigo_unico} - {self.nombre_establecimiento}"


class MaestroPersonal(models.Model):
    """Tabla maestra de personal asistencial/administrativo (MAESTRO_PERSONAL)."""

    id_personal = models.CharField(
        max_length=30,
        primary_key=True,
        db_column="Id_Personal",
        verbose_name="ID Personal HISMINSA",
    )
    id_tipo_documento = models.CharField(
        max_length=5,
        default="1",
        db_column="Id_Tipo_Documento",
        help_text="1=DNI, 2=CE, etc.",
    )
    numero_documento = models.CharField(
        max_length=20,
        db_index=True,
        db_column="Numero_Documento",
        verbose_name="Número de Documento (DNI)",
    )
    apellido_paterno_personal = models.CharField(
        max_length=80,
        db_column="Apellido_Paterno_Personal",
    )
    apellido_materno_personal = models.CharField(
        max_length=80,
        blank=True,
        default="",
        db_column="Apellido_Materno_Personal",
    )
    nombres_personal = models.CharField(
        max_length=100,
        db_column="Nombres_Personal",
    )
    fecha_nacimiento = models.DateField(
        null=True,
        blank=True,
        db_column="Fecha_Nacimiento",
    )
    id_condicion = models.CharField(
        max_length=10,
        null=True,
        blank=True,
        db_column="Id_Condicion",
    )
    id_profesion = models.CharField(
        max_length=10,
        null=True,
        blank=True,
        db_column="Id_Profesion",
    )
    id_colegio = models.CharField(
        max_length=10,
        null=True,
        blank=True,
        db_column="Id_Colegio",
    )
    numero_colegiatura = models.CharField(
        max_length=20,
        null=True,
        blank=True,
        db_index=True,
        db_column="Numero_Colegiatura",
    )
    establecimiento = models.ForeignKey(
        MaestroEstablecimiento,
        on_delete=models.DO_NOTHING,
        db_column="Id_Establecimiento",
        db_constraint=False,
        related_name="personal",
        null=True,
        blank=True,
        verbose_name="Establecimiento (Id_Establecimiento)",
    )
    fecha_alta = models.DateField(
        null=True,
        blank=True,
        db_column="Fecha_Alta",
    )
    fecha_baja = models.DateField(
        null=True,
        blank=True,
        db_column="Fecha_Baja",
    )

    class Meta:
        db_table = "MAESTRO_PERSONAL"
        verbose_name = "Personal HISMINSA"
        verbose_name_plural = "Personal HISMINSA"
        ordering = ["apellido_paterno_personal", "apellido_materno_personal", "nombres_personal"]
        indexes = [
            models.Index(
                fields=["numero_documento", "establecimiento"],
                name="idx_pers_doc_eess",
            ),
        ]

    def __str__(self):
        return f"{self.numero_documento} - {self.apellido_paterno_personal} {self.apellido_materno_personal}, {self.nombres_personal}"


class CuentaUsuario(models.Model):
    """
    Credenciales de acceso al aplicativo Dengue NTS 211.
    Se une con MAESTRO_PERSONAL (Id_Personal) y MAESTRO_HIS_ESTABLECIMIENTO (Id_Establecimiento).
    La contraseña inicial se genera a partir de Codigo_Unico del establecimiento.
    """

    class Rol(models.TextChoices):
        USUARIO = "usuario", "Usuario"
        ADMIN = "admin", "Administrador"

    class TipoUsuarioLogin(models.TextChoices):
        DNI = "DNI", "DNI del Personal (Numero_Documento)"
        COMPUESTO = "COMPUESTO", "Compuesto (Codigo_Unico + DNI)"
        CODIGO_UNICO = "CODIGO_UNICO", "Institucional (Codigo_Unico)"
        COLEGIATURA = "COLEGIATURA", "Número de Colegiatura (CMP/CEP)"
        SISTEMA = "SISTEMA", "Usuario local del sistema (admin)"

    username = models.CharField(
        max_length=50,
        unique=True,
        db_index=True,
        verbose_name="Usuario de acceso",
    )
    tipo_usuario_login = models.CharField(
        max_length=20,
        choices=TipoUsuarioLogin.choices,
        default=TipoUsuarioLogin.DNI,
        verbose_name="Estrategia de identificador de usuario",
    )
    personal = models.ForeignKey(
        MaestroPersonal,
        on_delete=models.DO_NOTHING,
        null=True,
        blank=True,
        related_name="cuentas_dengue",
        db_column="Id_Personal",
        db_constraint=False,
        verbose_name="Personal HISMINSA",
    )
    establecimiento = models.ForeignKey(
        MaestroEstablecimiento,
        on_delete=models.DO_NOTHING,
        null=True,
        blank=True,
        related_name="cuentas_dengue",
        db_column="Id_Establecimiento",
        db_constraint=False,
        verbose_name="Establecimiento (Id_Establecimiento)",
    )
    codigo_unico = models.CharField(
        max_length=20,
        null=True,
        blank=True,
        db_index=True,
        db_column="Codigo_Unico",
        verbose_name="Código Único del Establecimiento",
    )
    rol = models.CharField(
        max_length=15,
        choices=Rol.choices,
        default=Rol.USUARIO,
    )
    password = models.CharField(
        max_length=256,
        verbose_name="Hash Django (PBKDF2)",
        help_text="Hash compatible con django.contrib.auth.hashers.",
    )
    salt = models.CharField(
        max_length=32,
        blank=True,
        default="",
        help_text="Salt para compatibilidad con SHA-256 del prototipo HTML.",
    )
    password_hash_sha256 = models.CharField(
        max_length=64,
        blank=True,
        default="",
        help_text="Hash SHA-256(salt:clave) compatible con la lógica del HTML.",
    )
    must_change_password = models.BooleanField(
        default=True,
        verbose_name="Debe cambiar clave en el primer ingreso",
    )
    activo = models.BooleanField(default=True)
    intentos_fallidos = models.PositiveSmallIntegerField(default=0)
    bloqueado_hasta = models.DateTimeField(null=True, blank=True)
    ultimo_acceso = models.DateTimeField(null=True, blank=True)
    fecha_cambio_clave = models.DateTimeField(null=True, blank=True)
    creado_en = models.DateTimeField(default=timezone.now)
    creado_por = models.CharField(max_length=50, default="sistema")

    class Meta:
        db_table = "DENGUE_CUENTA_USUARIO"
        verbose_name = "Cuenta de Usuario"
        verbose_name_plural = "Cuentas de Usuario"
        ordering = ["rol", "username"]

    def __str__(self):
        return f"{self.username} ({self.rol})"

    @staticmethod
    def generar_sha256_con_salt(raw_password: str, salt: str | None = None) -> tuple[str, str]:
        """Genera salt y SHA-256(salt:clave) equivalente a hashPw(salt, pw) del HTML."""
        s = salt or secrets.token_hex(8)
        digest = hashlib.sha256(f"{s}:{raw_password}".encode("utf-8")).hexdigest()
        return s, digest

    def set_password_completa(self, raw_password: str, must_change: bool = False) -> None:
        """Actualiza tanto el hash nativo Django como el hash SHA-256 del prototipo."""
        self.password = make_password(raw_password)
        salt, digest = self.generar_sha256_con_salt(raw_password)
        self.salt = salt
        self.password_hash_sha256 = digest
        self.must_change_password = must_change
        if not must_change:
            self.fecha_cambio_clave = timezone.now()

    def set_initial_password_from_establecimiento(self) -> str:
        """Asigna el Codigo_Unico del establecimiento como contraseña inicial."""
        cod = (
            self.establecimiento.codigo_unico
            if self.establecimiento and self.establecimiento.codigo_unico
            else self.codigo_unico
        )
        if not cod:
            raise ValueError("La cuenta debe tener un establecimiento con Codigo_Unico.")
        clave_inicial = str(cod).strip()
        self.codigo_unico = clave_inicial
        self.set_password_completa(clave_inicial, must_change=True)
        return clave_inicial

    def verify_password(self, raw_password: str) -> bool:
        """Valida la clave contra PBKDF2 de Django."""
        return check_password(raw_password, self.password)


# ==============================================================================
# 2. CATÁLOGOS FIJOS DEL CURSO CLÍNICO Y CLASIFICACIÓN (NTS 211 / FLUJOGRAMA)
# ==============================================================================


class FaseEnfermedad(models.Model):
    """Fases clínicas fijas del dengue (Febril, Crítica, Recuperación)."""

    codigo = models.CharField(max_length=20, primary_key=True)
    nombre = models.CharField(max_length=50)
    dia_inicio_aprox = models.PositiveSmallIntegerField()
    dia_fin_aprox = models.PositiveSmallIntegerField(null=True, blank=True)
    duracion_horas_texto = models.CharField(max_length=80)
    riesgo_principal = models.CharField(max_length=180)
    indicacion_vigilancia = models.TextField()
    orden = models.PositiveSmallIntegerField()

    class Meta:
        db_table = "DENGUE_FASE_ENFERMEDAD"
        verbose_name = "Fase de la Enfermedad"
        verbose_name_plural = "Fases de la Enfermedad"
        ordering = ["orden"]

    def __str__(self):
        return self.nombre


class CurvaReferenciaCurso(models.Model):
    """Puntos fijos de referencia (días 1 a 10) para el gráfico del curso en el HTML."""

    dia = models.PositiveSmallIntegerField(primary_key=True)
    fase = models.ForeignKey(
        FaseEnfermedad,
        on_delete=models.PROTECT,
        related_name="puntos_curva",
    )
    temperatura_ref = models.DecimalField(max_digits=4, decimal_places=1)
    plaquetas_indice_ref = models.DecimalField(max_digits=4, decimal_places=2)

    class Meta:
        db_table = "DENGUE_CURVA_REFERENCIA_CURSO"
        verbose_name = "Curva de Referencia (Día)"
        verbose_name_plural = "Curva de Referencia (Días 1-10)"
        ordering = ["dia"]

    def __str__(self):
        return f"Día {self.dia} ({self.fase_id})"


class GrupoClasificacion(models.Model):
    """Grupos de manejo clínico NTS 211: C, B2, B1 y A."""

    codigo = models.CharField(max_length=5, primary_key=True)
    nombre = models.CharField(max_length=100)
    prioridad = models.PositiveSmallIntegerField(
        unique=True,
        help_text="1=C (más grave), 2=B2, 3=B1, 4=A (más leve).",
    )
    pregunta_flujograma = models.CharField(
        max_length=10,
        help_text="P1, P2, P3 o NINGUNA.",
    )
    resumen_criterios = models.TextField()
    lugar_atencion = models.CharField(max_length=150)
    tiempo_atencion = models.CharField(max_length=60)
    requiere_hospitalizacion = models.BooleanField(default=False)
    requiere_uci = models.BooleanField(default=False)
    color_hex_fondo = models.CharField(max_length=10)
    color_hex_borde = models.CharField(max_length=10)

    class Meta:
        db_table = "DENGUE_GRUPO_CLASIFICACION"
        verbose_name = "Grupo de Clasificación"
        verbose_name_plural = "Grupos de Clasificación"
        ordering = ["prioridad"]

    def __str__(self):
        return self.nombre


class CriterioClasificacion(models.Model):
    """
    Ítems fijos para clasificar un caso (P1 Grave/C, P2 Alarma/B2, P3 Riesgo/B1).
    Incluye tanto los checkboxes manuales como los criterios autodetectados por edad/gestación/IMC.
    """

    class TipoCriterio(models.TextChoices):
        GRAVE = "GRAVE", "P1 · Choque o dengue grave (Grupo C)"
        ALARMA = "ALARMA", "P2 · Signo de alarma (Grupo B2)"
        RIESGO_CLINICO = "RIESGO_CLINICO", "P3 · Factor de riesgo o vía oral (Grupo B1)"
        RIESGO_AUTOMATICO = "RIESGO_AUTOMATICO", "P3 · Riesgo automático por datos (Grupo B1)"

    codigo = models.CharField(max_length=30, primary_key=True)
    grupo = models.ForeignKey(
        GrupoClasificacion,
        on_delete=models.PROTECT,
        related_name="criterios",
    )
    tipo_criterio = models.CharField(max_length=25, choices=TipoCriterio.choices)
    etiqueta_corta = models.CharField(max_length=120)
    descripcion = models.TextField()
    es_autodetectable = models.BooleanField(default=False)
    orden = models.PositiveSmallIntegerField()
    activo = models.BooleanField(default=True)

    class Meta:
        db_table = "DENGUE_CRITERIO_CLASIFICACION"
        verbose_name = "Criterio de Clasificación"
        verbose_name_plural = "Criterios de Clasificación"
        ordering = ["grupo__prioridad", "orden"]

    def __str__(self):
        return f"[{self.grupo_id}] {self.etiqueta_corta}"


class Comorbilidad(models.Model):
    """Catálogo fijo de comorbilidades (COMORB) que definen Grupo B1 y dosis/precauciones."""

    codigo = models.CharField(max_length=20, primary_key=True)
    nombre = models.CharField(max_length=120)
    clasifica_minimo_grupo = models.ForeignKey(
        GrupoClasificacion,
        on_delete=models.PROTECT,
        related_name="comorbilidades_asociadas",
    )
    fuerza_esquema_am = models.BooleanField(
        default=True,
        help_text="Si es True, en adultos usa el esquema de Adulto Mayor / Comorbilidad.",
    )
    precaucion_paracetamol = models.BooleanField(
        default=False,
        help_text="True para hepatopatía (hep) y enfermedad renal crónica (erc).",
    )
    orden = models.PositiveSmallIntegerField()
    activo = models.BooleanField(default=True)

    class Meta:
        db_table = "DENGUE_COMORBILIDAD"
        verbose_name = "Comorbilidad"
        verbose_name_plural = "Comorbilidades"
        ordering = ["orden"]

    def __str__(self):
        return self.nombre


# ==============================================================================
# 3. ESQUEMAS DE HIDRATACIÓN POR GRUPO Y POBLACIÓN (DATA FIJA)
# ==============================================================================


class CategoriaPoblacion(models.Model):
    """Poblaciones fijas de dosificación: ADU, NINO, GEST, AM."""

    codigo = models.CharField(max_length=10, primary_key=True)
    nombre = models.CharField(max_length=80)
    criterio_edad_texto = models.CharField(max_length=150)
    tipo_goteo = models.CharField(max_length=30)
    factor_goteo_gtt_ml = models.PositiveSmallIntegerField(
        help_text="20 gtt/mL (macrogoteo adultos) o 60 gtt/mL (microgoteo niños).",
    )
    diuresis_min_ml_kg_h = models.DecimalField(max_digits=4, decimal_places=1)
    diuresis_max_ml_kg_h = models.DecimalField(max_digits=4, decimal_places=1)
    formula_peso_ideal_texto = models.TextField()

    class Meta:
        db_table = "DENGUE_CATEGORIA_POBLACION"
        verbose_name = "Categoría de Población"
        verbose_name_plural = "Categorías de Población"

    def __str__(self):
        return f"{self.codigo} - {self.nombre}"


class EsquemaHidratacion(models.Model):
    """Cabecera fija de los esquemas de hidratación oral/IV por Grupo y Población."""

    class ViaAdministracion(models.TextChoices):
        ORAL = "ORAL", "Vía Oral"
        IV = "IV", "Intravenosa (EV)"

    codigo = models.CharField(max_length=20, primary_key=True)
    grupo = models.ForeignKey(
        GrupoClasificacion,
        on_delete=models.PROTECT,
        related_name="esquemas_hidratacion",
    )
    poblacion = models.ForeignKey(
        CategoriaPoblacion,
        on_delete=models.PROTECT,
        related_name="esquemas_hidratacion",
    )
    via = models.CharField(max_length=10, choices=ViaAdministracion.choices)
    solucion_recomendada = models.CharField(max_length=150)
    tope_volumen_24h_ml = models.PositiveIntegerField(
        null=True,
        blank=True,
        help_text="Ej. 2000 mL en 24h para B1 Adulto Mayor o con Comorbilidad.",
    )
    max_repeticiones_carga = models.PositiveSmallIntegerField(
        null=True,
        blank=True,
        help_text="Máximo de cargas o bolos repetibles (ej. 3).",
    )
    criterio_mejora = models.TextField(blank=True, default="")
    conducta_si_no_mejora = models.TextField(blank=True, default="")
    observaciones = models.TextField(blank=True, default="")

    class Meta:
        db_table = "DENGUE_ESQUEMA_HIDRATACION"
        verbose_name = "Esquema de Hidratación"
        verbose_name_plural = "Esquemas de Hidratación"
        unique_together = [("grupo", "poblacion")]
        ordering = ["grupo__prioridad", "codigo"]

    def __str__(self):
        return f"{self.codigo} ({self.grupo_id} / {self.poblacion_id})"


class PasoEsquemaHidratacion(models.Model):
    """Pasos secuenciales fijos de cada esquema de hidratación (ESQ en HTML / Tabla 12 PPTX)."""

    class TipoPaso(models.TextChoices):
        BOLO = "BOLO", "Bolo / Reto inicial"
        CARGA = "CARGA", "Carga inicial"
        REDUCCION = "REDUCCION", "Reducción progresiva"
        MANTENIMIENTO = "MANTENIMIENTO", "Mantenimiento"
        ORAL = "ORAL", "Hidratación oral"

    esquema = models.ForeignKey(
        EsquemaHidratacion,
        on_delete=models.CASCADE,
        related_name="pasos",
    )
    orden_paso = models.PositiveSmallIntegerField()
    tipo_paso = models.CharField(max_length=20, choices=TipoPaso.choices)
    es_volumen_fijo = models.BooleanField(
        default=False,
        help_text="True para reto fijo de 250 mL en C_AM; False si es por kg.",
    )
    dosis_min = models.DecimalField(max_digits=7, decimal_places=2, null=True, blank=True)
    dosis_max = models.DecimalField(max_digits=7, decimal_places=2, null=True, blank=True)
    unidad_dosis = models.CharField(max_length=30)
    duracion_texto = models.CharField(max_length=60)
    observacion = models.TextField(blank=True, default="")

    class Meta:
        db_table = "DENGUE_PASO_HIDRATACION"
        verbose_name = "Paso de Esquema de Hidratación"
        verbose_name_plural = "Pasos de Esquemas de Hidratación"
        unique_together = [("esquema", "orden_paso")]
        ordering = ["esquema", "orden_paso"]

    def __str__(self):
        return f"{self.esquema_id} - Paso {self.orden_paso}: {self.dosis_min}-{self.dosis_max} {self.unidad_dosis}"


# ==============================================================================
# 4. TABLAS DE REFERENCIA CLÍNICA FIJA (ANEXO 12, TABLA 20, OMS IMC)
# ==============================================================================


class ReferenciaPresionAnexo12(models.Model):
    """
    Anexo 12 de la NTS 211: Valores mínimos, medios y máximos de PAS, PAD y PAM
    por edad y sexo (desde <7 días hasta 18 años).
    """

    class Sexo(models.TextChoices):
        FEMENINO = "F", "Femenino"
        MASCULINO = "M", "Masculino"

    sexo = models.CharField(max_length=1, choices=Sexo.choices)
    codigo_edad = models.CharField(max_length=10)
    etiqueta_edad = models.CharField(max_length=30)
    orden = models.PositiveSmallIntegerField()
    edad_dias_min = models.PositiveIntegerField(null=True, blank=True)
    edad_dias_max = models.PositiveIntegerField(null=True, blank=True)
    edad_anios_entero = models.PositiveSmallIntegerField(null=True, blank=True)
    pas_min = models.DecimalField(max_digits=5, decimal_places=1)
    pad_min = models.DecimalField(max_digits=5, decimal_places=1)
    pas_med = models.DecimalField(max_digits=5, decimal_places=1)
    pad_med = models.DecimalField(max_digits=5, decimal_places=1)
    pas_max = models.DecimalField(max_digits=5, decimal_places=1)
    pad_max = models.DecimalField(max_digits=5, decimal_places=1)
    pam_min = models.DecimalField(max_digits=5, decimal_places=1)
    pam_med = models.DecimalField(max_digits=5, decimal_places=1)
    pam_max = models.DecimalField(max_digits=5, decimal_places=1)

    class Meta:
        db_table = "DENGUE_REF_PA_ANEXO12"
        verbose_name = "Referencia PA/PAM (Anexo 12)"
        verbose_name_plural = "Referencias PA/PAM (Anexo 12)"
        unique_together = [("sexo", "codigo_edad")]
        ordering = ["sexo", "orden"]

    def __str__(self):
        return f"Anexo 12 ({self.sexo} - {self.etiqueta_edad})"


class ReferenciaPresionTabla20(models.Model):
    """
    Tabla 20 (1–17 años): Percentiles de talla (5, 10, 25, 50, 75, 90, 95)
    y límites de PAS/PAD (P50, P90, P95, P95+12).
    """

    edad_anios = models.PositiveSmallIntegerField(db_index=True)
    percentil_talla = models.PositiveSmallIntegerField()
    talla_cm = models.DecimalField(max_digits=5, decimal_places=1)
    pas_p50 = models.DecimalField(max_digits=5, decimal_places=1)
    pas_p90 = models.DecimalField(max_digits=5, decimal_places=1)
    pas_p95 = models.DecimalField(max_digits=5, decimal_places=1)
    pas_p95_mas_12 = models.DecimalField(max_digits=5, decimal_places=1)
    pad_p50 = models.DecimalField(max_digits=5, decimal_places=1)
    pad_p90 = models.DecimalField(max_digits=5, decimal_places=1)
    pad_p95 = models.DecimalField(max_digits=5, decimal_places=1)
    pad_p95_mas_12 = models.DecimalField(max_digits=5, decimal_places=1)

    class Meta:
        db_table = "DENGUE_REF_PA_TABLA20"
        verbose_name = "Referencia PA por Talla (Tabla 20)"
        verbose_name_plural = "Referencias PA por Talla (Tabla 20)"
        unique_together = [("edad_anios", "percentil_talla")]
        ordering = ["edad_anios", "percentil_talla"]

    def __str__(self):
        return f"Tabla 20 ({self.edad_anios} años, P{self.percentil_talla} talla={self.talla_cm} cm)"


class ReferenciaOmsImcLms(models.Model):
    """
    Parámetros LMS fijos de la OMS para IMC para la edad (0–228 meses) por sexo:
      - 0–60 meses: Patrones OMS 2006
      - 61–228 meses: Referencia OMS 2007
    """

    class Sexo(models.TextChoices):
        FEMENINO = "F", "Femenino"
        MASCULINO = "M", "Masculino"

    sexo = models.CharField(max_length=1, choices=Sexo.choices)
    mes_edad = models.PositiveSmallIntegerField()
    param_l = models.DecimalField(max_digits=10, decimal_places=4)
    param_m = models.DecimalField(max_digits=10, decimal_places=4)
    param_s = models.DecimalField(max_digits=10, decimal_places=5)
    fuente_oms = models.CharField(max_length=60)

    class Meta:
        db_table = "DENGUE_REF_OMS_IMC_LMS"
        verbose_name = "Referencia OMS IMC LMS"
        verbose_name_plural = "Referencias OMS IMC LMS"
        unique_together = [("sexo", "mes_edad")]
        ordering = ["sexo", "mes_edad"]

    def __str__(self):
        return f"OMS LMS ({self.sexo}, mes {self.mes_edad})"


class CorteClasificacionImc(models.Model):
    """Cortes fijos de clasificación nutricional (Adultos IMC OMS y Pediatría Z-score OMS)."""

    class Ambito(models.TextChoices):
        ADULTO = "ADULTO", "Adulto (≥18 años) por IMC"
        MENOR_5 = "MENOR_5", "Menor de 5 años por Puntaje Z OMS"
        DE_5_A_19 = "DE_5_A_19", "De 5 a 18 años por Puntaje Z OMS"

    ambito = models.CharField(max_length=15, choices=Ambito.choices)
    codigo = models.CharField(max_length=30)
    categoria = models.CharField(max_length=50)
    valor_min = models.DecimalField(max_digits=6, decimal_places=2, null=True, blank=True)
    valor_max = models.DecimalField(max_digits=6, decimal_places=2, null=True, blank=True)
    severidad = models.PositiveSmallIntegerField(default=0)
    usa_peso_ideal = models.BooleanField(default=False)
    es_factor_riesgo_b1 = models.BooleanField(default=False)
    orden = models.PositiveSmallIntegerField()

    class Meta:
        db_table = "DENGUE_CORTE_CLASIFICACION_IMC"
        verbose_name = "Corte de Clasificación IMC"
        verbose_name_plural = "Cortes de Clasificación IMC"
        unique_together = [("ambito", "codigo")]
        ordering = ["ambito", "orden"]

    def __str__(self):
        return f"{self.ambito} - {self.categoria}"


# ==============================================================================
# 5. PARACETAMOL, CONTRAINDICACIONES E INDICACIONES FIJAS
# ==============================================================================


class ReglaPosologiaParacetamol(models.Model):
    """Reglas fijas de dosificación de paracetamol (NTS 211 y consenso del flujo)."""

    codigo = models.CharField(max_length=20, primary_key=True)
    poblacion = models.CharField(max_length=50)
    dosis_min_mg_o_mgkg = models.DecimalField(max_digits=7, decimal_places=2)
    dosis_max_mg_o_mgkg = models.DecimalField(max_digits=7, decimal_places=2)
    es_por_kg = models.BooleanField(default=False)
    intervalo_horas_texto = models.CharField(max_length=30)
    max_dosis_24h = models.PositiveSmallIntegerField(null=True, blank=True)
    tope_diario_valor = models.DecimalField(max_digits=7, decimal_places=2)
    tope_diario_unidad = models.CharField(max_length=20)
    nota_clinica = models.TextField()

    class Meta:
        db_table = "DENGUE_POSOLOGIA_PARACETAMOL"
        verbose_name = "Regla de Posología de Paracetamol"
        verbose_name_plural = "Reglas de Posología de Paracetamol"

    def __str__(self):
        return f"{self.codigo} - {self.poblacion}"


class PresentacionParacetamol(models.Model):
    """Presentaciones comerciales/institucionales fijas de paracetamol en el prototipo HTML."""

    codigo = models.CharField(max_length=10, primary_key=True)
    nombre = models.CharField(max_length=100)
    concentracion_mg_por_ml = models.DecimalField(
        max_digits=6, decimal_places=2, null=True, blank=True
    )
    mg_por_tableta = models.DecimalField(
        max_digits=6, decimal_places=2, null=True, blank=True
    )
    gotas_por_ml = models.PositiveSmallIntegerField(null=True, blank=True)
    mg_por_gota = models.DecimalField(
        max_digits=5, decimal_places=2, null=True, blank=True
    )
    peso_minimo_recomendado_kg = models.DecimalField(
        max_digits=5, decimal_places=1, null=True, blank=True
    )
    nota_uso = models.TextField(blank=True, default="")
    orden = models.PositiveSmallIntegerField()

    class Meta:
        db_table = "DENGUE_PRESENTACION_PARACETAMOL"
        verbose_name = "Presentación de Paracetamol"
        verbose_name_plural = "Presentaciones de Paracetamol"
        ordering = ["orden"]

    def __str__(self):
        return self.nombre


class MedicamentoContraindicado(models.Model):
    """Fármacos estrictamente prohibidos o a evitar según grupo clínico."""

    codigo = models.CharField(max_length=30, primary_key=True)
    nombre = models.CharField(max_length=120)
    aplica_todos_grupos = models.BooleanField(default=True)
    solo_grupo_especifico = models.ForeignKey(
        GrupoClasificacion,
        on_delete=models.PROTECT,
        null=True,
        blank=True,
        related_name="contraindicaciones_especificas",
    )
    nivel_prohibicion = models.CharField(max_length=40)
    motivo = models.TextField()
    orden = models.PositiveSmallIntegerField()

    class Meta:
        db_table = "DENGUE_MEDICAMENTO_CONTRAINDICADO"
        verbose_name = "Medicamento Contraindicado"
        verbose_name_plural = "Medicamentos Contraindicados"
        ordering = ["orden"]

    def __str__(self):
        return self.nombre


class IndicacionClinicaFija(models.Model):
    """Indicaciones fijas, educación en signos de alarma, seguimiento, reglas generales y alta."""

    class Categoria(models.TextChoices):
        FIEBRE_MEDIOS_FISICOS = "FIEBRE_MEDIOS_FISICOS", "Manejo físico de fiebre"
        ALARMA_EDUCACION = "ALARMA_EDUCACION", "Educación: signos de alarma"
        SEGUIMIENTO = "SEGUIMIENTO", "Control y seguimiento"
        CRITERIO_ALTA = "CRITERIO_ALTA", "Criterio de alta"
        REGLA_GENERAL = "REGLA_GENERAL", "Regla general NTS 211"

    codigo = models.CharField(max_length=40, primary_key=True)
    categoria = models.CharField(max_length=30, choices=Categoria.choices)
    grupo_aplica = models.ForeignKey(
        GrupoClasificacion,
        on_delete=models.PROTECT,
        null=True,
        blank=True,
        related_name="indicaciones",
        help_text="Null si aplica a todos los grupos.",
    )
    texto = models.TextField()
    orden = models.PositiveSmallIntegerField()
    activo = models.BooleanField(default=True)

    class Meta:
        db_table = "DENGUE_INDICACION_CLINICA"
        verbose_name = "Indicación Clínica Fija"
        verbose_name_plural = "Indicaciones Clínicas Fijas"
        ordering = ["categoria", "orden"]

    def __str__(self):
        return f"[{self.categoria}] {self.codigo}"


# ==============================================================================
# 6. VADEMÉCUM DEL DENGUE (MEDICAMENTOS PERMITIDOS Y PERSONALIZABLES)
# ==============================================================================


class VademecumMedicamento(models.Model):
    """
    Catálogo de medicamentos para el manejo del dengue.

    - origen=NTS   : datos de la NTS N.° 211-MINSA/DGIESP-2024 (referencia de la norma).
                     No pueden eliminarse; solo se puede modificar su estado activo.
    - origen=CUSTOM: medicamentos agregados o ajustados por el establecimiento.
                     Pueden editarse y eliminarse libremente por un administrador.

    Los filtros de grupo, población y fase permiten mostrar solo los medicamentos
    relevantes para el contexto clínico en pantalla.
    """

    class Origen(models.TextChoices):
        NTS = "NTS", "Norma NTS 211 (referencia)"
        CUSTOM = "CUSTOM", "Personalizado / Establecimiento"

    class Via(models.TextChoices):
        ORAL = "ORAL", "Vía Oral"
        IV = "IV", "Intravenosa (EV)"
        IM = "IM", "Intramuscular"
        SL = "SL", "Sublingual"
        TOPICA = "TOPICA", "Tópica"
        MULTIPLE = "MULTIPLE", "Múltiples vías"

    class TipoUso(models.TextChoices):
        INDICADO = "INDICADO", "Indicado / Recomendado"
        CONTRAINDICADO = "CONTRAINDICADO", "Contraindicado / Evitar"
        PRECAUCION = "PRECAUCION", "Usar con precaución"

    nombre = models.CharField(max_length=150, verbose_name="Nombre comercial / genérico")
    principio_activo = models.CharField(max_length=150, verbose_name="Principio activo")
    origen = models.CharField(
        max_length=10,
        choices=Origen.choices,
        default=Origen.CUSTOM,
        verbose_name="Origen del registro",
    )
    tipo_uso = models.CharField(
        max_length=20,
        choices=TipoUso.choices,
        default=TipoUso.INDICADO,
        verbose_name="Tipo de uso",
    )
    via = models.CharField(
        max_length=10,
        choices=Via.choices,
        default=Via.ORAL,
        verbose_name="Vía de administración",
    )
    grupo = models.ForeignKey(
        GrupoClasificacion,
        on_delete=models.PROTECT,
        null=True,
        blank=True,
        related_name="vademecum_medicamentos",
        verbose_name="Grupo clínico (null = todos los grupos)",
        help_text="Dejar vacío si aplica a todos los grupos de clasificación.",
    )
    poblacion = models.ForeignKey(
        CategoriaPoblacion,
        on_delete=models.PROTECT,
        null=True,
        blank=True,
        related_name="vademecum_medicamentos",
        verbose_name="Población (null = todas)",
        help_text="Dejar vacío si aplica a todas las poblaciones.",
    )
    fase = models.ForeignKey(
        FaseEnfermedad,
        on_delete=models.PROTECT,
        null=True,
        blank=True,
        related_name="vademecum_medicamentos",
        verbose_name="Fase del dengue (null = todas)",
        help_text="Dejar vacío si aplica a todas las fases.",
    )
    indicacion = models.TextField(
        verbose_name="Indicación clínica",
        help_text="Descripción del uso clínico, cuándo y por qué se usa.",
    )
    dosis_descripcion = models.TextField(
        blank=True,
        default="",
        verbose_name="Descripción de dosis",
        help_text="Dosis, frecuencia y duración según NTS u otros criterios.",
    )
    contraindicaciones_texto = models.TextField(
        blank=True,
        default="",
        verbose_name="Contraindicaciones y advertencias",
    )
    precauciones_texto = models.TextField(
        blank=True,
        default="",
        verbose_name="Precauciones de uso",
    )
    activo = models.BooleanField(default=True, verbose_name="Activo en el Vademécum")
    orden = models.PositiveSmallIntegerField(default=0, verbose_name="Orden de presentación")
    creado_en = models.DateTimeField(default=timezone.now, verbose_name="Fecha de creación")
    modificado_en = models.DateTimeField(auto_now=True, verbose_name="Última modificación")
    modificado_por = models.CharField(
        max_length=50,
        blank=True,
        default="",
        verbose_name="Modificado por (username)",
    )

    class Meta:
        db_table = "DENGUE_VADEMECUM_MEDICAMENTO"
        verbose_name = "Medicamento del Vademécum"
        verbose_name_plural = "Vademécum del Dengue"
        ordering = ["orden", "tipo_uso", "nombre"]
        indexes = [
            models.Index(fields=["origen", "activo"], name="idx_vadem_origen_activo"),
            models.Index(fields=["tipo_uso", "activo"], name="idx_vadem_tipo_activo"),
        ]

    def __str__(self):
        return f"[{self.tipo_uso}] {self.nombre} ({self.origen})"
