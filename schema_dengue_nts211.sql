-- =============================================================================
-- ESQUEMA DE BASE DE DATOS Y DATA FIJA — GUÍA DE ATENCIÓN DEL DENGUE
-- Motor destino: Microsoft SQL Server (T-SQL 2016+)
-- Base normativa: NTS N.° 211-MINSA/DGIESP-2024, Flujograma y Prototipo HTML
-- Alcance: Solo tablas estructurales, catálogos/referencias con DATA FIJA (no calculada)
--          e integración HISMINSA (MAESTRO_ESTABLECIMIENTO + MAESTRO_PERSONAL)
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

-- -----------------------------------------------------------------------------
-- 1. TABLAS MAESTRAS HISMINSA Y CREDENCIALES DE ACCESO
--    (Si dbo.MAESTRO_ESTABLECIMIENTO y dbo.MAESTRO_PERSONAL ya existen en su BD
--     HISMINSA, estos bloques las respetan sin recrearlas)
-- -----------------------------------------------------------------------------

IF OBJECT_ID(N'dbo.MAESTRO_ESTABLECIMIENTO', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.MAESTRO_ESTABLECIMIENTO (
        Id_Establecimiento INT NOT NULL,
        Codigo_Unico NVARCHAR(20) NOT NULL,
        Nombre_Establecimiento NVARCHAR(200) NOT NULL,
        Ubigueo NVARCHAR(10) NULL,
        Codigo_Disa NVARCHAR(10) NULL,
        Disa NVARCHAR(150) NULL,
        Codigo_Red NVARCHAR(10) NULL,
        Red NVARCHAR(150) NULL,
        Codigo_Microred NVARCHAR(10) NULL,
        Microred NVARCHAR(150) NULL,
        Categoria NVARCHAR(20) NULL,
        Activo BIT NOT NULL CONSTRAINT DF_MAESTRO_EST_Activo DEFAULT (1),
        CONSTRAINT PK_MAESTRO_ESTABLECIMIENTO PRIMARY KEY CLUSTERED (Id_Establecimiento),
        CONSTRAINT UQ_MAESTRO_EST_Codigo_Unico UNIQUE (Codigo_Unico)
    );
END;
GO

IF OBJECT_ID(N'dbo.MAESTRO_PERSONAL', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.MAESTRO_PERSONAL (
        Id_Personal NVARCHAR(30) NOT NULL,
        Id_Tipo_Documento NVARCHAR(5) NOT NULL CONSTRAINT DF_MAESTRO_PERS_TipoDoc DEFAULT (N'1'),
        Numero_Documento NVARCHAR(20) NOT NULL,
        Apellido_Paterno NVARCHAR(80) NOT NULL,
        Apellido_Materno NVARCHAR(80) NOT NULL CONSTRAINT DF_MAESTRO_PERS_ApeMat DEFAULT (N''),
        Nombres NVARCHAR(100) NOT NULL,
        Fecha_Nacimiento DATE NULL,
        Id_Condicion NVARCHAR(10) NULL,
        Id_Profesion NVARCHAR(10) NULL,
        Id_Colegio NVARCHAR(10) NULL,
        Numero_Colegiatura NVARCHAR(20) NULL,
        Codigo_Unico NVARCHAR(20) NULL,
        Activo BIT NOT NULL CONSTRAINT DF_MAESTRO_PERS_Activo DEFAULT (1),
        CONSTRAINT PK_MAESTRO_PERSONAL PRIMARY KEY CLUSTERED (Id_Personal),
        CONSTRAINT FK_MAESTRO_PERS_ESTAB FOREIGN KEY (Codigo_Unico)
            REFERENCES dbo.MAESTRO_ESTABLECIMIENTO (Codigo_Unico)
    );
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'idx_pers_doc_eess' AND object_id = OBJECT_ID(N'dbo.MAESTRO_PERSONAL')
)
BEGIN
    CREATE NONCLUSTERED INDEX idx_pers_doc_eess
        ON dbo.MAESTRO_PERSONAL (Numero_Documento, Codigo_Unico);
END;
GO

IF OBJECT_ID(N'dbo.DENGUE_CUENTA_USUARIO', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.DENGUE_CUENTA_USUARIO (
        id INT IDENTITY(1,1) NOT NULL,
        username NVARCHAR(50) NOT NULL,
        tipo_usuario_login NVARCHAR(20) NOT NULL CONSTRAINT DF_DENGUE_CTA_TipoLogin DEFAULT (N'DNI'),
        Id_Personal NVARCHAR(30) NULL,
        Codigo_Unico NVARCHAR(20) NULL,
        rol NVARCHAR(15) NOT NULL CONSTRAINT DF_DENGUE_CTA_Rol DEFAULT (N'usuario'),
        password NVARCHAR(256) NOT NULL,
        salt NVARCHAR(32) NOT NULL CONSTRAINT DF_DENGUE_CTA_Salt DEFAULT (N''),
        password_hash_sha256 NVARCHAR(64) NOT NULL CONSTRAINT DF_DENGUE_CTA_Hash DEFAULT (N''),
        must_change_password BIT NOT NULL CONSTRAINT DF_DENGUE_CTA_MustChange DEFAULT (1),
        activo BIT NOT NULL CONSTRAINT DF_DENGUE_CTA_Activo DEFAULT (1),
        intentos_fallidos SMALLINT NOT NULL CONSTRAINT DF_DENGUE_CTA_Intentos DEFAULT (0),
        bloqueado_hasta DATETIME2(0) NULL,
        ultimo_acceso DATETIME2(0) NULL,
        fecha_cambio_clave DATETIME2(0) NULL,
        creado_en DATETIME2(0) NOT NULL CONSTRAINT DF_DENGUE_CTA_CreadoEn DEFAULT (SYSDATETIME()),
        creado_por NVARCHAR(50) NOT NULL CONSTRAINT DF_DENGUE_CTA_CreadoPor DEFAULT (N'sistema'),
        CONSTRAINT PK_DENGUE_CUENTA_USUARIO PRIMARY KEY CLUSTERED (id),
        CONSTRAINT UQ_DENGUE_CTA_Username UNIQUE (username),
        CONSTRAINT FK_DENGUE_CTA_PERSONAL FOREIGN KEY (Id_Personal)
            REFERENCES dbo.MAESTRO_PERSONAL (Id_Personal),
        CONSTRAINT FK_DENGUE_CTA_ESTAB FOREIGN KEY (Codigo_Unico)
            REFERENCES dbo.MAESTRO_ESTABLECIMIENTO (Codigo_Unico)
    );
END;
GO

-- -----------------------------------------------------------------------------
-- 2. TABLAS DE DATA FIJA CLÍNICA Y NORMATIVA (NO CALCULADA)
-- -----------------------------------------------------------------------------

IF OBJECT_ID(N'dbo.DENGUE_FASE_ENFERMEDAD', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.DENGUE_FASE_ENFERMEDAD (
        codigo NVARCHAR(20) NOT NULL,
        nombre NVARCHAR(50) NOT NULL,
        dia_inicio_aprox SMALLINT NOT NULL,
        dia_fin_aprox SMALLINT NULL,
        duracion_horas_texto NVARCHAR(80) NOT NULL,
        riesgo_principal NVARCHAR(180) NOT NULL,
        indicacion_vigilancia NVARCHAR(MAX) NOT NULL,
        orden SMALLINT NOT NULL,
        CONSTRAINT PK_DENGUE_FASE_ENFERMEDAD PRIMARY KEY CLUSTERED (codigo)
    );
END;
GO

IF OBJECT_ID(N'dbo.DENGUE_CURVA_REFERENCIA_CURSO', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.DENGUE_CURVA_REFERENCIA_CURSO (
        dia SMALLINT NOT NULL,
        fase_id NVARCHAR(20) NOT NULL,
        temperatura_ref DECIMAL(4,1) NOT NULL,
        plaquetas_indice_ref DECIMAL(4,2) NOT NULL,
        CONSTRAINT PK_DENGUE_CURVA_REFERENCIA PRIMARY KEY CLUSTERED (dia),
        CONSTRAINT FK_DENGUE_CURVA_FASE FOREIGN KEY (fase_id)
            REFERENCES dbo.DENGUE_FASE_ENFERMEDAD (codigo)
    );
END;
GO

IF OBJECT_ID(N'dbo.DENGUE_GRUPO_CLASIFICACION', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.DENGUE_GRUPO_CLASIFICACION (
        codigo NVARCHAR(5) NOT NULL,
        nombre NVARCHAR(100) NOT NULL,
        prioridad SMALLINT NOT NULL,
        pregunta_flujograma NVARCHAR(10) NOT NULL,
        resumen_criterios NVARCHAR(MAX) NOT NULL,
        lugar_atencion NVARCHAR(150) NOT NULL,
        tiempo_atencion NVARCHAR(60) NOT NULL,
        requiere_hospitalizacion BIT NOT NULL CONSTRAINT DF_DENGUE_GRP_Hosp DEFAULT (0),
        requiere_uci BIT NOT NULL CONSTRAINT DF_DENGUE_GRP_Uci DEFAULT (0),
        color_hex_fondo NVARCHAR(10) NOT NULL,
        color_hex_borde NVARCHAR(10) NOT NULL,
        CONSTRAINT PK_DENGUE_GRUPO_CLASIFICACION PRIMARY KEY CLUSTERED (codigo),
        CONSTRAINT UQ_DENGUE_GRP_Prioridad UNIQUE (prioridad)
    );
END;
GO

IF OBJECT_ID(N'dbo.DENGUE_CRITERIO_CLASIFICACION', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.DENGUE_CRITERIO_CLASIFICACION (
        codigo NVARCHAR(30) NOT NULL,
        grupo_id NVARCHAR(5) NOT NULL,
        tipo_criterio NVARCHAR(25) NOT NULL,
        etiqueta_corta NVARCHAR(120) NOT NULL,
        descripcion NVARCHAR(MAX) NOT NULL,
        es_autodetectable BIT NOT NULL CONSTRAINT DF_DENGUE_CRIT_Auto DEFAULT (0),
        orden SMALLINT NOT NULL,
        activo BIT NOT NULL CONSTRAINT DF_DENGUE_CRIT_Activo DEFAULT (1),
        CONSTRAINT PK_DENGUE_CRITERIO_CLASIFICACION PRIMARY KEY CLUSTERED (codigo),
        CONSTRAINT FK_DENGUE_CRIT_GRUPO FOREIGN KEY (grupo_id)
            REFERENCES dbo.DENGUE_GRUPO_CLASIFICACION (codigo)
    );
END;
GO

IF OBJECT_ID(N'dbo.DENGUE_COMORBILIDAD', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.DENGUE_COMORBILIDAD (
        codigo NVARCHAR(20) NOT NULL,
        nombre NVARCHAR(120) NOT NULL,
        clasifica_minimo_grupo_id NVARCHAR(5) NOT NULL,
        fuerza_esquema_am BIT NOT NULL CONSTRAINT DF_DENGUE_COM_AM DEFAULT (1),
        precaucion_paracetamol BIT NOT NULL CONSTRAINT DF_DENGUE_COM_Para DEFAULT (0),
        orden SMALLINT NOT NULL,
        activo BIT NOT NULL CONSTRAINT DF_DENGUE_COM_Activo DEFAULT (1),
        CONSTRAINT PK_DENGUE_COMORBILIDAD PRIMARY KEY CLUSTERED (codigo),
        CONSTRAINT FK_DENGUE_COM_GRUPO FOREIGN KEY (clasifica_minimo_grupo_id)
            REFERENCES dbo.DENGUE_GRUPO_CLASIFICACION (codigo)
    );
END;
GO

IF OBJECT_ID(N'dbo.DENGUE_CATEGORIA_POBLACION', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.DENGUE_CATEGORIA_POBLACION (
        codigo NVARCHAR(10) NOT NULL,
        nombre NVARCHAR(80) NOT NULL,
        criterio_edad_texto NVARCHAR(150) NOT NULL,
        tipo_goteo NVARCHAR(30) NOT NULL,
        factor_goteo_gtt_ml SMALLINT NOT NULL,
        diuresis_min_ml_kg_h DECIMAL(4,1) NOT NULL,
        diuresis_max_ml_kg_h DECIMAL(4,1) NOT NULL,
        formula_peso_ideal_texto NVARCHAR(MAX) NOT NULL,
        CONSTRAINT PK_DENGUE_CATEGORIA_POBLACION PRIMARY KEY CLUSTERED (codigo)
    );
END;
GO

IF OBJECT_ID(N'dbo.DENGUE_ESQUEMA_HIDRATACION', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.DENGUE_ESQUEMA_HIDRATACION (
        codigo NVARCHAR(20) NOT NULL,
        grupo_id NVARCHAR(5) NOT NULL,
        poblacion_id NVARCHAR(10) NOT NULL,
        via NVARCHAR(10) NOT NULL,
        solucion_recomendada NVARCHAR(150) NOT NULL,
        tope_volumen_24h_ml INT NULL,
        max_repeticiones_carga SMALLINT NULL,
        criterio_mejora NVARCHAR(MAX) NOT NULL CONSTRAINT DF_DENGUE_ESQ_Mej DEFAULT (N''),
        conducta_si_no_mejora NVARCHAR(MAX) NOT NULL CONSTRAINT DF_DENGUE_ESQ_NoMej DEFAULT (N''),
        observaciones NVARCHAR(MAX) NOT NULL CONSTRAINT DF_DENGUE_ESQ_Obs DEFAULT (N''),
        CONSTRAINT PK_DENGUE_ESQUEMA_HIDRATACION PRIMARY KEY CLUSTERED (codigo),
        CONSTRAINT UQ_DENGUE_ESQ_Grupo_Pob UNIQUE (grupo_id, poblacion_id),
        CONSTRAINT FK_DENGUE_ESQ_GRUPO FOREIGN KEY (grupo_id)
            REFERENCES dbo.DENGUE_GRUPO_CLASIFICACION (codigo),
        CONSTRAINT FK_DENGUE_ESQ_POB FOREIGN KEY (poblacion_id)
            REFERENCES dbo.DENGUE_CATEGORIA_POBLACION (codigo)
    );
END;
GO

IF OBJECT_ID(N'dbo.DENGUE_PASO_HIDRATACION', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.DENGUE_PASO_HIDRATACION (
        id INT IDENTITY(1,1) NOT NULL,
        esquema_id NVARCHAR(20) NOT NULL,
        orden_paso SMALLINT NOT NULL,
        tipo_paso NVARCHAR(20) NOT NULL,
        es_volumen_fijo BIT NOT NULL CONSTRAINT DF_DENGUE_PASO_Fijo DEFAULT (0),
        dosis_min DECIMAL(7,2) NULL,
        dosis_max DECIMAL(7,2) NULL,
        unidad_dosis NVARCHAR(30) NOT NULL,
        duracion_texto NVARCHAR(60) NOT NULL,
        observacion NVARCHAR(MAX) NOT NULL CONSTRAINT DF_DENGUE_PASO_Obs DEFAULT (N''),
        CONSTRAINT PK_DENGUE_PASO_HIDRATACION PRIMARY KEY CLUSTERED (id),
        CONSTRAINT UQ_DENGUE_PASO_Esq_Orden UNIQUE (esquema_id, orden_paso),
        CONSTRAINT FK_DENGUE_PASO_ESQUEMA FOREIGN KEY (esquema_id)
            REFERENCES dbo.DENGUE_ESQUEMA_HIDRATACION (codigo) ON DELETE CASCADE
    );
END;
GO

IF OBJECT_ID(N'dbo.DENGUE_REF_PA_ANEXO12', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.DENGUE_REF_PA_ANEXO12 (
        id INT IDENTITY(1,1) NOT NULL,
        sexo NCHAR(1) NOT NULL,
        codigo_edad NVARCHAR(10) NOT NULL,
        etiqueta_edad NVARCHAR(30) NOT NULL,
        orden SMALLINT NOT NULL,
        edad_dias_min INT NULL,
        edad_dias_max INT NULL,
        edad_anios_entero SMALLINT NULL,
        pas_min DECIMAL(5,1) NOT NULL,
        pad_min DECIMAL(5,1) NOT NULL,
        pas_med DECIMAL(5,1) NOT NULL,
        pad_med DECIMAL(5,1) NOT NULL,
        pas_max DECIMAL(5,1) NOT NULL,
        pad_max DECIMAL(5,1) NOT NULL,
        pam_min DECIMAL(5,1) NOT NULL,
        pam_med DECIMAL(5,1) NOT NULL,
        pam_max DECIMAL(5,1) NOT NULL,
        CONSTRAINT PK_DENGUE_REF_PA_ANEXO12 PRIMARY KEY CLUSTERED (id),
        CONSTRAINT UQ_DENGUE_A12_Sexo_Edad UNIQUE (sexo, codigo_edad)
    );
END;
GO

IF OBJECT_ID(N'dbo.DENGUE_REF_PA_TABLA20', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.DENGUE_REF_PA_TABLA20 (
        id INT IDENTITY(1,1) NOT NULL,
        edad_anios SMALLINT NOT NULL,
        percentil_talla SMALLINT NOT NULL,
        talla_cm DECIMAL(5,1) NOT NULL,
        pas_p50 DECIMAL(5,1) NOT NULL,
        pas_p90 DECIMAL(5,1) NOT NULL,
        pas_p95 DECIMAL(5,1) NOT NULL,
        pas_p95_mas_12 DECIMAL(5,1) NOT NULL,
        pad_p50 DECIMAL(5,1) NOT NULL,
        pad_p90 DECIMAL(5,1) NOT NULL,
        pad_p95 DECIMAL(5,1) NOT NULL,
        pad_p95_mas_12 DECIMAL(5,1) NOT NULL,
        CONSTRAINT PK_DENGUE_REF_PA_TABLA20 PRIMARY KEY CLUSTERED (id),
        CONSTRAINT UQ_DENGUE_T20_Edad_Pct UNIQUE (edad_anios, percentil_talla)
    );
END;
GO

IF OBJECT_ID(N'dbo.DENGUE_REF_OMS_IMC_LMS', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.DENGUE_REF_OMS_IMC_LMS (
        id INT IDENTITY(1,1) NOT NULL,
        sexo NCHAR(1) NOT NULL,
        mes_edad SMALLINT NOT NULL,
        param_l DECIMAL(10,4) NOT NULL,
        param_m DECIMAL(10,4) NOT NULL,
        param_s DECIMAL(10,5) NOT NULL,
        fuente_oms NVARCHAR(60) NOT NULL,
        CONSTRAINT PK_DENGUE_REF_OMS_IMC_LMS PRIMARY KEY CLUSTERED (id),
        CONSTRAINT UQ_DENGUE_OMS_Sexo_Mes UNIQUE (sexo, mes_edad)
    );
END;
GO

IF OBJECT_ID(N'dbo.DENGUE_CORTE_CLASIFICACION_IMC', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.DENGUE_CORTE_CLASIFICACION_IMC (
        id INT IDENTITY(1,1) NOT NULL,
        ambito NVARCHAR(15) NOT NULL,
        codigo NVARCHAR(30) NOT NULL,
        categoria NVARCHAR(50) NOT NULL,
        valor_min DECIMAL(6,2) NULL,
        valor_max DECIMAL(6,2) NULL,
        severidad SMALLINT NOT NULL CONSTRAINT DF_DENGUE_IMC_Sev DEFAULT (0),
        usa_peso_ideal BIT NOT NULL CONSTRAINT DF_DENGUE_IMC_Ideal DEFAULT (0),
        es_factor_riesgo_b1 BIT NOT NULL CONSTRAINT DF_DENGUE_IMC_B1 DEFAULT (0),
        orden SMALLINT NOT NULL,
        CONSTRAINT PK_DENGUE_CORTE_CLASIFICACION_IMC PRIMARY KEY CLUSTERED (id),
        CONSTRAINT UQ_DENGUE_IMC_Ambito_Cod UNIQUE (ambito, codigo)
    );
END;
GO

IF OBJECT_ID(N'dbo.DENGUE_POSOLOGIA_PARACETAMOL', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.DENGUE_POSOLOGIA_PARACETAMOL (
        codigo NVARCHAR(20) NOT NULL,
        poblacion NVARCHAR(50) NOT NULL,
        dosis_min_mg_o_mgkg DECIMAL(7,2) NOT NULL,
        dosis_max_mg_o_mgkg DECIMAL(7,2) NOT NULL,
        es_por_kg BIT NOT NULL CONSTRAINT DF_DENGUE_POSO_PorKg DEFAULT (0),
        intervalo_horas_texto NVARCHAR(30) NOT NULL,
        max_dosis_24h SMALLINT NULL,
        tope_diario_valor DECIMAL(7,2) NOT NULL,
        tope_diario_unidad NVARCHAR(20) NOT NULL,
        nota_clinica NVARCHAR(MAX) NOT NULL,
        CONSTRAINT PK_DENGUE_POSOLOGIA_PARACETAMOL PRIMARY KEY CLUSTERED (codigo)
    );
END;
GO

IF OBJECT_ID(N'dbo.DENGUE_PRESENTACION_PARACETAMOL', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.DENGUE_PRESENTACION_PARACETAMOL (
        codigo NVARCHAR(10) NOT NULL,
        nombre NVARCHAR(100) NOT NULL,
        concentracion_mg_por_ml DECIMAL(6,2) NULL,
        mg_por_tableta DECIMAL(6,2) NULL,
        gotas_por_ml SMALLINT NULL,
        mg_por_gota DECIMAL(5,2) NULL,
        peso_minimo_recomendado_kg DECIMAL(5,1) NULL,
        nota_uso NVARCHAR(MAX) NOT NULL CONSTRAINT DF_DENGUE_PRES_Nota DEFAULT (N''),
        orden SMALLINT NOT NULL,
        CONSTRAINT PK_DENGUE_PRESENTACION_PARACETAMOL PRIMARY KEY CLUSTERED (codigo)
    );
END;
GO

IF OBJECT_ID(N'dbo.DENGUE_MEDICAMENTO_CONTRAINDICADO', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.DENGUE_MEDICAMENTO_CONTRAINDICADO (
        codigo NVARCHAR(30) NOT NULL,
        nombre NVARCHAR(120) NOT NULL,
        aplica_todos_grupos BIT NOT NULL CONSTRAINT DF_DENGUE_CONTRA_Todos DEFAULT (1),
        solo_grupo_especifico_id NVARCHAR(5) NULL,
        nivel_prohibicion NVARCHAR(40) NOT NULL,
        motivo NVARCHAR(MAX) NOT NULL,
        orden SMALLINT NOT NULL,
        CONSTRAINT PK_DENGUE_MEDICAMENTO_CONTRAIND PRIMARY KEY CLUSTERED (codigo),
        CONSTRAINT FK_DENGUE_CONTRA_GRUPO FOREIGN KEY (solo_grupo_especifico_id)
            REFERENCES dbo.DENGUE_GRUPO_CLASIFICACION (codigo)
    );
END;
GO

IF OBJECT_ID(N'dbo.DENGUE_INDICACION_CLINICA', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.DENGUE_INDICACION_CLINICA (
        codigo NVARCHAR(40) NOT NULL,
        categoria NVARCHAR(30) NOT NULL,
        grupo_aplica_id NVARCHAR(5) NULL,
        texto NVARCHAR(MAX) NOT NULL,
        orden SMALLINT NOT NULL,
        activo BIT NOT NULL CONSTRAINT DF_DENGUE_IND_Activo DEFAULT (1),
        CONSTRAINT PK_DENGUE_INDICACION_CLINICA PRIMARY KEY CLUSTERED (codigo),
        CONSTRAINT FK_DENGUE_IND_GRUPO FOREIGN KEY (grupo_aplica_id)
            REFERENCES dbo.DENGUE_GRUPO_CLASIFICACION (codigo)
    );
END;
GO

-- -----------------------------------------------------------------------------
-- 3. POBLADO DE DATA FIJA (TRANSACCIONAL E IDEMPOTENTE)
-- -----------------------------------------------------------------------------

BEGIN TRANSACTION;

INSERT INTO dbo.DENGUE_FASE_ENFERMEDAD (codigo, nombre, dia_inicio_aprox, dia_fin_aprox, duracion_horas_texto, riesgo_principal, indicacion_vigilancia, orden) VALUES (N'FEBRIL', N'Febril', 1, 3, N'2 a 7 días (aprox. días 1–3)', N'Deshidratación', N'Al final de esta fase, al caer la fiebre, pueden aparecer los signos de alarma.', 1);
INSERT INTO dbo.DENGUE_FASE_ENFERMEDAD (codigo, nombre, dia_inicio_aprox, dia_fin_aprox, duracion_horas_texto, riesgo_principal, indicacion_vigilancia, orden) VALUES (N'CRITICA', N'Crítica', 4, 6, N'24 a 48 horas al caer la fiebre (aprox. días 4–6)', N'Choque, sangrado y daño de órganos por fuga plasmática', N'Empieza al caer la fiebre: vigilar signos de alarma y diuresis horaria.', 2);
INSERT INTO dbo.DENGUE_FASE_ENFERMEDAD (codigo, nombre, dia_inicio_aprox, dia_fin_aprox, duracion_horas_texto, riesgo_principal, indicacion_vigilancia, orden) VALUES (N'RECUPERACION', N'Recuperación', 7, NULL, N'48 a 72 horas (aprox. desde día 7)', N'Sobrecarga de líquidos', N'Mejoran los síntomas y la diuresis; vigilar sobrecarga hídrica.', 3);

INSERT INTO dbo.DENGUE_CURVA_REFERENCIA_CURSO (dia, fase_id, temperatura_ref, plaquetas_indice_ref) VALUES (1, N'FEBRIL', 39.0, 0.78);
INSERT INTO dbo.DENGUE_CURVA_REFERENCIA_CURSO (dia, fase_id, temperatura_ref, plaquetas_indice_ref) VALUES (2, N'FEBRIL', 39.5, 0.7);
INSERT INTO dbo.DENGUE_CURVA_REFERENCIA_CURSO (dia, fase_id, temperatura_ref, plaquetas_indice_ref) VALUES (3, N'FEBRIL', 39.6, 0.6);
INSERT INTO dbo.DENGUE_CURVA_REFERENCIA_CURSO (dia, fase_id, temperatura_ref, plaquetas_indice_ref) VALUES (4, N'CRITICA', 38.6, 0.46);
INSERT INTO dbo.DENGUE_CURVA_REFERENCIA_CURSO (dia, fase_id, temperatura_ref, plaquetas_indice_ref) VALUES (5, N'CRITICA', 37.6, 0.34);
INSERT INTO dbo.DENGUE_CURVA_REFERENCIA_CURSO (dia, fase_id, temperatura_ref, plaquetas_indice_ref) VALUES (6, N'CRITICA', 37.2, 0.3);
INSERT INTO dbo.DENGUE_CURVA_REFERENCIA_CURSO (dia, fase_id, temperatura_ref, plaquetas_indice_ref) VALUES (7, N'RECUPERACION', 37.1, 0.36);
INSERT INTO dbo.DENGUE_CURVA_REFERENCIA_CURSO (dia, fase_id, temperatura_ref, plaquetas_indice_ref) VALUES (8, N'RECUPERACION', 37.1, 0.5);
INSERT INTO dbo.DENGUE_CURVA_REFERENCIA_CURSO (dia, fase_id, temperatura_ref, plaquetas_indice_ref) VALUES (9, N'RECUPERACION', 37.1, 0.62);
INSERT INTO dbo.DENGUE_CURVA_REFERENCIA_CURSO (dia, fase_id, temperatura_ref, plaquetas_indice_ref) VALUES (10, N'RECUPERACION', 37.1, 0.74);

INSERT INTO dbo.DENGUE_GRUPO_CLASIFICACION (codigo, nombre, prioridad, pregunta_flujograma, resumen_criterios, lugar_atencion, tiempo_atencion, requiere_hospitalizacion, requiere_uci, color_hex_fondo, color_hex_borde) VALUES (N'C', N'Grupo C · Dengue grave', 1, N'P1', N'Choque · dificultad respiratoria · sangrado grave · daño de órgano.', N'Urgencia y referencia a UCI', N'Inmediata', 1, 1, N'#F7C6CB', N'#B4232F');
INSERT INTO dbo.DENGUE_GRUPO_CLASIFICACION (codigo, nombre, prioridad, pregunta_flujograma, resumen_criterios, lugar_atencion, tiempo_atencion, requiere_hospitalizacion, requiere_uci, color_hex_fondo, color_hex_borde) VALUES (N'B2', N'Grupo B2 · Con signos de alarma', 2, N'P2', N'Dolor abdominal intenso · vómitos persistentes · sangrado de mucosas o piel · letargia · derrame seroso · lipotimia · hepatomegalia >2 cm · hematocrito en aumento. Basta con uno.', N'Hospital o unidad de vigilancia clínica de dengue', N'Menos de 30 min', 1, 0, N'#FAD6B8', N'#B45309');
INSERT INTO dbo.DENGUE_GRUPO_CLASIFICACION (codigo, nombre, prioridad, pregunta_flujograma, resumen_criterios, lugar_atencion, tiempo_atencion, requiere_hospitalizacion, requiere_uci, color_hex_fondo, color_hex_borde) VALUES (N'B1', N'Grupo B1 · Sin alarma, con riesgo', 3, N'P3', N'Gestante, <1 año o >65 años · obesidad mórbida · comorbilidad · riesgo social · no tolera la vía oral u orina menos de 1 vez cada 6 h. Basta con uno.', N'Observación u hospitalización (UVICLIN o EESS)', N'30–60 min', 1, 0, N'#FBEDA8', N'#8A6D00');
INSERT INTO dbo.DENGUE_GRUPO_CLASIFICACION (codigo, nombre, prioridad, pregunta_flujograma, resumen_criterios, lugar_atencion, tiempo_atencion, requiere_hospitalizacion, requiere_uci, color_hex_fondo, color_hex_borde) VALUES (N'A', N'Grupo A · Sin alarma, sin riesgo', 4, N'NINGUNA', N'Tolera la vía oral · orina al menos 1 vez cada 6 h · sin signos de alarma · sin comorbilidad ni riesgo social.', N'Hogar, con control cada 24 h', N'—', 0, 0, N'#C9E7C0', N'#2F7D32');

INSERT INTO dbo.DENGUE_CRITERIO_CLASIFICACION (codigo, grupo_id, tipo_criterio, etiqueta_corta, descripcion, es_autodetectable, orden, activo) VALUES (N'choque', N'C', N'GRAVE', N'Choque', N'Choque: pulso débil, llenado capilar >2 s, frialdad, PA baja o presión de pulso ≤20', 0, 1, 1);
INSERT INTO dbo.DENGUE_CRITERIO_CLASIFICACION (codigo, grupo_id, tipo_criterio, etiqueta_corta, descripcion, es_autodetectable, orden, activo) VALUES (N'sdr', N'C', N'GRAVE', N'Dificultad respiratoria por fuga de plasma', N'Dificultad respiratoria por fuga de plasma', 0, 2, 1);
INSERT INTO dbo.DENGUE_CRITERIO_CLASIFICACION (codigo, grupo_id, tipo_criterio, etiqueta_corta, descripcion, es_autodetectable, orden, activo) VALUES (N'sang', N'C', N'GRAVE', N'Sangrado grave', N'Sangrado grave', 0, 3, 1);
INSERT INTO dbo.DENGUE_CRITERIO_CLASIFICACION (codigo, grupo_id, tipo_criterio, etiqueta_corta, descripcion, es_autodetectable, orden, activo) VALUES (N'organo', N'C', N'GRAVE', N'Daño de órgano', N'Daño de órgano: TGO/TGP ≥1000, Glasgow <15, convulsiones, miocarditis', 0, 4, 1);
INSERT INTO dbo.DENGUE_CRITERIO_CLASIFICACION (codigo, grupo_id, tipo_criterio, etiqueta_corta, descripcion, es_autodetectable, orden, activo) VALUES (N'dolor', N'B2', N'ALARMA', N'Dolor abdominal intenso y continuo', N'Dolor abdominal intenso y continuo', 0, 1, 1);
INSERT INTO dbo.DENGUE_CRITERIO_CLASIFICACION (codigo, grupo_id, tipo_criterio, etiqueta_corta, descripcion, es_autodetectable, orden, activo) VALUES (N'vom', N'B2', N'ALARMA', N'Vómitos persistentes', N'Vómitos persistentes', 0, 2, 1);
INSERT INTO dbo.DENGUE_CRITERIO_CLASIFICACION (codigo, grupo_id, tipo_criterio, etiqueta_corta, descripcion, es_autodetectable, orden, activo) VALUES (N'mucosa', N'B2', N'ALARMA', N'Sangrado de mucosas o piel', N'Sangrado de mucosas o piel', 0, 3, 1);
INSERT INTO dbo.DENGUE_CRITERIO_CLASIFICACION (codigo, grupo_id, tipo_criterio, etiqueta_corta, descripcion, es_autodetectable, orden, activo) VALUES (N'letargia', N'B2', N'ALARMA', N'Letargia o irritabilidad', N'Letargia o irritabilidad', 0, 4, 1);
INSERT INTO dbo.DENGUE_CRITERIO_CLASIFICACION (codigo, grupo_id, tipo_criterio, etiqueta_corta, descripcion, es_autodetectable, orden, activo) VALUES (N'derrame', N'B2', N'ALARMA', N'Derrame seroso (ascitis, pleural)', N'Derrame seroso (ascitis, pleural)', 0, 5, 1);
INSERT INTO dbo.DENGUE_CRITERIO_CLASIFICACION (codigo, grupo_id, tipo_criterio, etiqueta_corta, descripcion, es_autodetectable, orden, activo) VALUES (N'lipo', N'B2', N'ALARMA', N'Lipotimia', N'Lipotimia', 0, 6, 1);
INSERT INTO dbo.DENGUE_CRITERIO_CLASIFICACION (codigo, grupo_id, tipo_criterio, etiqueta_corta, descripcion, es_autodetectable, orden, activo) VALUES (N'hepato', N'B2', N'ALARMA', N'Hepatomegalia >2 cm', N'Hepatomegalia >2 cm', 0, 7, 1);
INSERT INTO dbo.DENGUE_CRITERIO_CLASIFICACION (codigo, grupo_id, tipo_criterio, etiqueta_corta, descripcion, es_autodetectable, orden, activo) VALUES (N'hto', N'B2', N'ALARMA', N'Hematocrito en aumento progresivo', N'Hematocrito en aumento progresivo', 0, 8, 1);
INSERT INTO dbo.DENGUE_CRITERIO_CLASIFICACION (codigo, grupo_id, tipo_criterio, etiqueta_corta, descripcion, es_autodetectable, orden, activo) VALUES (N'social', N'B1', N'RIESGO_CLINICO', N'Riesgo social', N'Riesgo social: vive solo, lejos o sin transporte', 0, 1, 1);
INSERT INTO dbo.DENGUE_CRITERIO_CLASIFICACION (codigo, grupo_id, tipo_criterio, etiqueta_corta, descripcion, es_autodetectable, orden, activo) VALUES (N'novo', N'B1', N'RIESGO_CLINICO', N'No tolera la vía oral', N'No tolera la vía oral', 0, 2, 1);
INSERT INTO dbo.DENGUE_CRITERIO_CLASIFICACION (codigo, grupo_id, tipo_criterio, etiqueta_corta, descripcion, es_autodetectable, orden, activo) VALUES (N'oliguria', N'B1', N'RIESGO_CLINICO', N'Orina menos de 1 vez cada 6 h', N'Orina menos de 1 vez cada 6 h', 0, 3, 1);
INSERT INTO dbo.DENGUE_CRITERIO_CLASIFICACION (codigo, grupo_id, tipo_criterio, etiqueta_corta, descripcion, es_autodetectable, orden, activo) VALUES (N'gestante', N'B1', N'RIESGO_AUTOMATICO', N'Gestante', N'Paciente mujer gestante (detectado en datos del paso 1).', 1, 10, 1);
INSERT INTO dbo.DENGUE_CRITERIO_CLASIFICACION (codigo, grupo_id, tipo_criterio, etiqueta_corta, descripcion, es_autodetectable, orden, activo) VALUES (N'menor_1a', N'B1', N'RIESGO_AUTOMATICO', N'Menor de 1 año', N'Edad menor a 1 año (detectado en datos del paso 1).', 1, 11, 1);
INSERT INTO dbo.DENGUE_CRITERIO_CLASIFICACION (codigo, grupo_id, tipo_criterio, etiqueta_corta, descripcion, es_autodetectable, orden, activo) VALUES (N'mayor_65a', N'B1', N'RIESGO_AUTOMATICO', N'Mayor de 65 años', N'Adulto mayor >65 años (detectado en datos del paso 1).', 1, 12, 1);
INSERT INTO dbo.DENGUE_CRITERIO_CLASIFICACION (codigo, grupo_id, tipo_criterio, etiqueta_corta, descripcion, es_autodetectable, orden, activo) VALUES (N'obesidad_morbida', N'B1', N'RIESGO_AUTOMATICO', N'Obesidad mórbida (IMC ≥40)', N'Adulto con IMC >= 40 kg/m² (detectado en datos del paso 1).', 1, 13, 1);

INSERT INTO dbo.DENGUE_COMORBILIDAD (codigo, nombre, clasifica_minimo_grupo_id, fuerza_esquema_am, precaucion_paracetamol, orden, activo) VALUES (N'hta', N'Hipertensión arterial', N'B1', 1, 0, 1, 1);
INSERT INTO dbo.DENGUE_COMORBILIDAD (codigo, nombre, clasifica_minimo_grupo_id, fuerza_esquema_am, precaucion_paracetamol, orden, activo) VALUES (N'dm', N'Diabetes', N'B1', 1, 0, 2, 1);
INSERT INTO dbo.DENGUE_COMORBILIDAD (codigo, nombre, clasifica_minimo_grupo_id, fuerza_esquema_am, precaucion_paracetamol, orden, activo) VALUES (N'asma', N'Asma', N'B1', 1, 0, 3, 1);
INSERT INTO dbo.DENGUE_COMORBILIDAD (codigo, nombre, clasifica_minimo_grupo_id, fuerza_esquema_am, precaucion_paracetamol, orden, activo) VALUES (N'erc', N'Enfermedad renal crónica', N'B1', 1, 1, 4, 1);
INSERT INTO dbo.DENGUE_COMORBILIDAD (codigo, nombre, clasifica_minimo_grupo_id, fuerza_esquema_am, precaucion_paracetamol, orden, activo) VALUES (N'hep', N'Hepatopatía', N'B1', 1, 1, 5, 1);
INSERT INTO dbo.DENGUE_COMORBILIDAD (codigo, nombre, clasifica_minimo_grupo_id, fuerza_esquema_am, precaucion_paracetamol, orden, activo) VALUES (N'gas', N'Gastritis o úlcera', N'B1', 1, 0, 6, 1);
INSERT INTO dbo.DENGUE_COMORBILIDAD (codigo, nombre, clasifica_minimo_grupo_id, fuerza_esquema_am, precaucion_paracetamol, orden, activo) VALUES (N'acoag', N'Uso de anticoagulantes', N'B1', 1, 0, 7, 1);
INSERT INTO dbo.DENGUE_COMORBILIDAD (codigo, nombre, clasifica_minimo_grupo_id, fuerza_esquema_am, precaucion_paracetamol, orden, activo) VALUES (N'otra', N'Otra comorbilidad relevante', N'B1', 1, 0, 8, 1);

INSERT INTO dbo.DENGUE_CATEGORIA_POBLACION (codigo, nombre, criterio_edad_texto, tipo_goteo, factor_goteo_gtt_ml, diuresis_min_ml_kg_h, diuresis_max_ml_kg_h, formula_peso_ideal_texto) VALUES (N'ADU', N'Adulto', N'Edad >= 18 y <= 65 años, no gestante, sin comorbilidad', N'macrogoteo', 20, 1.0, 3.0, N'Hombre: 50 + 0.91 × (talla - 152.4); Mujer: 45.5 + 0.91 × (talla - 152.4)');
INSERT INTO dbo.DENGUE_CATEGORIA_POBLACION (codigo, nombre, criterio_edad_texto, tipo_goteo, factor_goteo_gtt_ml, diuresis_min_ml_kg_h, diuresis_max_ml_kg_h, formula_peso_ideal_texto) VALUES (N'NINO', N'Niño', N'Edad < 18 años', N'microgoteo', 60, 1.5, 2.0, N'Lactante: (talla²×1.65)/1000; 1-6a: (edad×2)+8; 7-12a: ((edad×7)-5)/2; >12a: 0.9×(talla-88 V / -92 M)');
INSERT INTO dbo.DENGUE_CATEGORIA_POBLACION (codigo, nombre, criterio_edad_texto, tipo_goteo, factor_goteo_gtt_ml, diuresis_min_ml_kg_h, diuresis_max_ml_kg_h, formula_peso_ideal_texto) VALUES (N'GEST', N'Gestante', N'Paciente mujer gestante', N'macrogoteo', 20, 1.0, 3.0, N'Si IMC pregestacional >= 25: ideal pregestacional + ganancia esperada (1kg 1er trim; luego 0.28 o 0.22 kg/sem)');
INSERT INTO dbo.DENGUE_CATEGORIA_POBLACION (codigo, nombre, criterio_edad_texto, tipo_goteo, factor_goteo_gtt_ml, diuresis_min_ml_kg_h, diuresis_max_ml_kg_h, formula_peso_ideal_texto) VALUES (N'AM', N'Adulto mayor o con comorbilidad', N'Edad > 65 años o adulto con al menos una comorbilidad', N'macrogoteo', 20, 1.0, 3.0, N'Igual que adulto si IMC >= 25 (peso ideal)');

INSERT INTO dbo.DENGUE_ESQUEMA_HIDRATACION (codigo, grupo_id, poblacion_id, via, solucion_recomendada, tope_volumen_24h_ml, max_repeticiones_carga, criterio_mejora, conducta_si_no_mejora, observaciones) VALUES (N'A_ADU', N'A', N'ADU', N'ORAL', N'Agua, suero oral, jugos, sopas', NULL, NULL, N'Control cada 24 h hasta 24–48 h tras caer la fiebre.', N'Si aparece algún signo de alarma, acudir de inmediato (se maneja como Grupo B2).', N'Mínimo 2 litros al día.');
INSERT INTO dbo.DENGUE_ESQUEMA_HIDRATACION (codigo, grupo_id, poblacion_id, via, solucion_recomendada, tope_volumen_24h_ml, max_repeticiones_carga, criterio_mejora, conducta_si_no_mejora, observaciones) VALUES (N'A_NINO', N'A', N'NINO', N'ORAL', N'Suero oral, líquidos orales, lactancia materna en lactante', NULL, NULL, N'Control cada 24 h hasta 24–48 h tras caer la fiebre.', N'Si aparece algún signo de alarma, acudir de inmediato (se maneja como Grupo B2).', N'Calcular volumen mínimo diario con fórmula Holliday-Segar (4-2-1 mL/kg/h × 24 h).');
INSERT INTO dbo.DENGUE_ESQUEMA_HIDRATACION (codigo, grupo_id, poblacion_id, via, solucion_recomendada, tope_volumen_24h_ml, max_repeticiones_carga, criterio_mejora, conducta_si_no_mejora, observaciones) VALUES (N'B1_ADU', N'B1', N'ADU', N'IV', N'Lactato de Ringer o suero salino 0.9 %', NULL, NULL, N'En cuanto tolere la vía oral, retirar vía IV y continuar líquidos orales.', N'Si aparece un signo de alarma, pasar a Grupo B2.', N'Vía oral abundante; IV de mantenimiento solo si no bebe, bebe poco o está deshidratado.');
INSERT INTO dbo.DENGUE_ESQUEMA_HIDRATACION (codigo, grupo_id, poblacion_id, via, solucion_recomendada, tope_volumen_24h_ml, max_repeticiones_carga, criterio_mejora, conducta_si_no_mejora, observaciones) VALUES (N'B1_NINO', N'B1', N'NINO', N'IV', N'Lactato de Ringer o suero salino 0.9 %', NULL, NULL, N'Reevaluar cada hora; al tolerar vía oral retirar vía IV.', N'Si aparece un signo de alarma, pasar a Grupo B2.', N'Mantenimiento IV 2–3 mL/kg/h.');
INSERT INTO dbo.DENGUE_ESQUEMA_HIDRATACION (codigo, grupo_id, poblacion_id, via, solucion_recomendada, tope_volumen_24h_ml, max_repeticiones_carga, criterio_mejora, conducta_si_no_mejora, observaciones) VALUES (N'B1_GEST', N'B1', N'GEST', N'IV', N'Lactato de Ringer o suero salino 0.9 %', NULL, NULL, N'Monitoreo cada hora y vigilancia fetal.', N'Si aparece un signo de alarma, pasar a Grupo B2.', N'Dosis individualizada, manejo conjunto con Ginecología.');
INSERT INTO dbo.DENGUE_ESQUEMA_HIDRATACION (codigo, grupo_id, poblacion_id, via, solucion_recomendada, tope_volumen_24h_ml, max_repeticiones_carga, criterio_mejora, conducta_si_no_mejora, observaciones) VALUES (N'B1_AM', N'B1', N'AM', N'IV', N'Lactato de Ringer o suero salino 0.9 %', 2000, NULL, N'Monitoreo cada hora.', N'Si aparece un signo de alarma, pasar a Grupo B2.', N'Máximo 2000 mL en 24 h (≈83 mL/h); referencia 2–4 mL/kg/h sin superar el tope.');
INSERT INTO dbo.DENGUE_ESQUEMA_HIDRATACION (codigo, grupo_id, poblacion_id, via, solucion_recomendada, tope_volumen_24h_ml, max_repeticiones_carga, criterio_mejora, conducta_si_no_mejora, observaciones) VALUES (N'B2_ADU', N'B2', N'ADU', N'IV', N'Lactato de Ringer o suero salino 0.9 %', NULL, 3, N'Desaparecen signos de alarma y diuresis >= 1 mL/kg/h: bajar ritmo cada 2–4 h hasta mantenimiento.', N'Repetir carga inicial (máximo 3 cargas); si persiste, manejar como Grupo C.', N'Hospitalizar; hidratación IV inmediata (<30 min).');
INSERT INTO dbo.DENGUE_ESQUEMA_HIDRATACION (codigo, grupo_id, poblacion_id, via, solucion_recomendada, tope_volumen_24h_ml, max_repeticiones_carga, criterio_mejora, conducta_si_no_mejora, observaciones) VALUES (N'B2_NINO', N'B2', N'NINO', N'IV', N'Lactato de Ringer o suero salino 0.9 %', NULL, 3, N'Desaparecen signos de alarma y diuresis 1.5–2 mL/kg/h: bajar ritmo cada 2–4 h.', N'Repetir carga inicial (máximo 3 cargas); si persiste, manejar como Grupo C.', N'Hospitalizar; hidratación IV inmediata (<30 min).');
INSERT INTO dbo.DENGUE_ESQUEMA_HIDRATACION (codigo, grupo_id, poblacion_id, via, solucion_recomendada, tope_volumen_24h_ml, max_repeticiones_carga, criterio_mejora, conducta_si_no_mejora, observaciones) VALUES (N'B2_AM', N'B2', N'AM', N'IV', N'Lactato de Ringer o suero salino 0.9 %', NULL, 3, N'Desaparecen signos de alarma y diuresis >= 1 mL/kg/h: bajar ritmo progresivamente.', N'Repetir carga inicial (máximo 3 cargas); si persiste, manejar como Grupo C.', N'Monitoreo clínico cada hora y balance hídrico.');
INSERT INTO dbo.DENGUE_ESQUEMA_HIDRATACION (codigo, grupo_id, poblacion_id, via, solucion_recomendada, tope_volumen_24h_ml, max_repeticiones_carga, criterio_mejora, conducta_si_no_mejora, observaciones) VALUES (N'C_ADU', N'C', N'ADU', N'IV', N'Lactato de Ringer o suero salino 0.9 %', NULL, 3, N'Desaparecen signos de choque y diuresis >= 1 mL/kg/h: bajar ritmo según tabla.', N'Repetir bolo (2.º y 3.er), descartar sangrado oculto, sobrecarga o infección, considerar inotrópico.', N'Urgencia UCI; 2 vías venosas, O2, sonda vesical, flujo urinario meta 1–3 mL/kg/h.');
INSERT INTO dbo.DENGUE_ESQUEMA_HIDRATACION (codigo, grupo_id, poblacion_id, via, solucion_recomendada, tope_volumen_24h_ml, max_repeticiones_carga, criterio_mejora, conducta_si_no_mejora, observaciones) VALUES (N'C_NINO', N'C', N'NINO', N'IV', N'Lactato de Ringer o suero salino 0.9 %', NULL, 3, N'Desaparecen signos de choque y diuresis 1.5–2 mL/kg/h: bajar ritmo según tabla.', N'Repetir bolo (2.º y 3.er), descartar sangrado oculto y considerar inotrópico.', N'Urgencia UCI; 2 vías venosas, O2, sonda vesical.');
INSERT INTO dbo.DENGUE_ESQUEMA_HIDRATACION (codigo, grupo_id, poblacion_id, via, solucion_recomendada, tope_volumen_24h_ml, max_repeticiones_carga, criterio_mejora, conducta_si_no_mejora, observaciones) VALUES (N'C_GEST', N'C', N'GEST', N'IV', N'Lactato de Ringer o suero salino 0.9 %', NULL, 3, N'Desaparecen signos de choque y diuresis >= 1 mL/kg/h: bajar ritmo según tabla.', N'Repetir bolo; si tiene comorbilidad usar reto de 250 mL en 15–30 min c/15 min.', N'Manejo con Ginecología y vigilancia fetal.');
INSERT INTO dbo.DENGUE_ESQUEMA_HIDRATACION (codigo, grupo_id, poblacion_id, via, solucion_recomendada, tope_volumen_24h_ml, max_repeticiones_carga, criterio_mejora, conducta_si_no_mejora, observaciones) VALUES (N'C_AM', N'C', N'AM', N'IV', N'Lactato de Ringer o suero salino 0.9 %', NULL, 3, N'Si mejora: 5, 4, 3 y 2 mL/kg/h con monitoreo cada hora.', N'Repetir reto de 250 mL en 15–30 min (hasta 3 veces) si choque persiste y no hay sobrecarga; valorar inotrópicos.', N'Reto fijo de 250 mL.');

INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'A_ADU', 1, N'ORAL', 1, 2000.0, NULL, N'mL/día', N'24 h', N'Mínimo 2 litros diarios por vía oral.');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'A_NINO', 1, N'ORAL', 0, NULL, NULL, N'Holliday-Segar', N'24 h', N'4 mL/kg/h primeros 10 kg + 2 mL/kg/h siguientes 10 kg + 1 mL/kg/h adicional.');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'B1_ADU', 1, N'MANTENIMIENTO', 0, 2.0, 4.0, N'mL/kg/h', N'24 h', N'Solo si no tolera o no bebe suficiente vía oral.');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'B1_NINO', 1, N'MANTENIMIENTO', 0, 2.0, 3.0, N'mL/kg/h', N'24 h', N'Solo si no bebe o está deshidratado.');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'B1_GEST', 1, N'MANTENIMIENTO', 0, NULL, NULL, N'Individualizada', N'Según Ginecología', N'Dosis individualizada con Ginecología.');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'B1_AM', 1, N'MANTENIMIENTO', 0, 2.0, 4.0, N'mL/kg/h', N'24 h', N'No superar tope de 2000 mL en 24 h (≈83 mL/h).');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'B2_ADU', 1, N'CARGA', 0, 10.0, 10.0, N'mL/kg/h', N'1 h (carga inicial)', N'Carga inicial');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'B2_ADU', 2, N'REDUCCION', 0, 5.0, 7.0, N'mL/kg/h', N'2–4 h', N'Reducción progresiva');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'B2_ADU', 3, N'REDUCCION', 0, 3.0, 5.0, N'mL/kg/h', N'2–4 h', N'Reducción progresiva');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'B2_ADU', 4, N'REDUCCION', 0, 2.0, 4.0, N'mL/kg/h', N'24 h', N'Reducción progresiva');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'B2_NINO', 1, N'CARGA', 0, 5.0, 7.0, N'mL/kg/h', N'1 h (carga inicial)', N'Carga inicial');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'B2_NINO', 2, N'REDUCCION', 0, 3.0, 5.0, N'mL/kg/h', N'2–4 h', N'Reducción progresiva');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'B2_NINO', 3, N'REDUCCION', 0, 2.0, 3.0, N'mL/kg/h', N'2–4 h', N'Reducción progresiva');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'B2_NINO', 4, N'REDUCCION', 0, 2.0, 3.0, N'mL/kg/h', N'24–48 h', N'Reducción progresiva');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'B2_AM', 1, N'CARGA', 0, 5.0, 5.0, N'mL/kg/h', N'1 h (carga inicial)', N'Carga inicial');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'B2_AM', 2, N'REDUCCION', 0, 4.0, 4.0, N'mL/kg/h', N'2–4 h', N'Reducción progresiva');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'B2_AM', 3, N'REDUCCION', 0, 3.0, 3.0, N'mL/kg/h', N'2–4 h', N'Reducción progresiva');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'B2_AM', 4, N'REDUCCION', 0, 2.0, 2.0, N'mL/kg/h', N'24–48 h', N'Reducción progresiva');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'C_ADU', 1, N'BOLO', 0, 20.0, 20.0, N'mL/kg', N'15–30 min', N'Bolo / reto inicial');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'C_ADU', 2, N'REDUCCION', 0, 10.0, 10.0, N'mL/kg/h', N'1–2 h', N'Reducción progresiva');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'C_ADU', 3, N'REDUCCION', 0, 5.0, 7.0, N'mL/kg/h', N'2–4 h', N'Reducción progresiva');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'C_ADU', 4, N'REDUCCION', 0, 3.0, 5.0, N'mL/kg/h', N'2–4 h', N'Reducción progresiva');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'C_ADU', 5, N'REDUCCION', 0, 2.0, 4.0, N'mL/kg/h', N'24–48 h', N'Reducción progresiva');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'C_NINO', 1, N'BOLO', 0, 20.0, 20.0, N'mL/kg', N'15–30 min', N'Bolo / reto inicial');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'C_NINO', 2, N'REDUCCION', 0, 10.0, 10.0, N'mL/kg/h', N'1 h', N'Reducción progresiva');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'C_NINO', 3, N'REDUCCION', 0, 5.0, 7.0, N'mL/kg/h', N'1–2 h', N'Reducción progresiva');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'C_NINO', 4, N'REDUCCION', 0, 3.0, 5.0, N'mL/kg/h', N'2–4 h', N'Reducción progresiva');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'C_NINO', 5, N'REDUCCION', 0, 2.0, 3.0, N'mL/kg/h', N'24–48 h', N'Reducción progresiva');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'C_GEST', 1, N'BOLO', 0, 10.0, 10.0, N'mL/kg', N'15–30 min', N'Bolo / reto inicial');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'C_GEST', 2, N'REDUCCION', 0, 10.0, 10.0, N'mL/kg/h', N'1–2 h', N'Reducción progresiva');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'C_GEST', 3, N'REDUCCION', 0, 5.0, 7.0, N'mL/kg/h', N'4–6 h', N'Reducción progresiva');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'C_GEST', 4, N'REDUCCION', 0, 3.0, 5.0, N'mL/kg/h', N'2–4 h', N'Reducción progresiva');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'C_GEST', 5, N'REDUCCION', 0, 2.0, 4.0, N'mL/kg/h', N'24–48 h', N'Reducción progresiva');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'C_AM', 1, N'BOLO', 1, 250.0, 250.0, N'mL', N'15–30 min', N'Bolo / reto inicial');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'C_AM', 2, N'REDUCCION', 0, 5.0, 5.0, N'mL/kg/h', N'1–2 h', N'Reducción progresiva');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'C_AM', 3, N'REDUCCION', 0, 4.0, 4.0, N'mL/kg/h', N'4–6 h', N'Reducción progresiva');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'C_AM', 4, N'REDUCCION', 0, 3.0, 3.0, N'mL/kg/h', N'2–4 h', N'Reducción progresiva');
INSERT INTO dbo.DENGUE_PASO_HIDRATACION (esquema_id, orden_paso, tipo_paso, es_volumen_fijo, dosis_min, dosis_max, unidad_dosis, duracion_texto, observacion) VALUES (N'C_AM', 5, N'REDUCCION', 0, 2.0, 2.0, N'mL/kg/h', N'24–48 h', N'Reducción progresiva');

INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'F', N'<7d', N'<7 días', 1, 0, 7, NULL, 62.5, 42.1, 71.8, 50.5, 81.1, 58.9, 48.9, 57.6, 66.3);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'F', N'8-30d', N'8–30 días', 2, 8, 30, NULL, 69.7, 39.2, 81.7, 50.7, 93.7, 62.2, 49.4, 61.1, 72.7);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'F', N'1-5m', N'1–5 meses', 3, 31, 180, NULL, 79.8, 38.9, 92.0, 49.5, 104.2, 60.1, 52.5, 63.7, 74.8);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'F', N'6-11m', N'6–11 meses', 4, 181, 364, NULL, 79.9, 42.9, 94.5, 52.5, 109.1, 62.1, 55.2, 66.5, 77.8);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'F', N'1', N'1 año', 5, NULL, NULL, 1, 80.2, 43.2, 93.0, 52.4, 105.8, 61.6, 55.5, 65.9, 76.3);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'F', N'2', N'2 años', 6, NULL, NULL, 2, 83.7, 48.2, 94.6, 57.0, 105.5, 65.8, 60.1, 69.5, 79.1);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'F', N'3', N'3 años', 7, NULL, NULL, 3, 79.9, 45.3, 92.6, 55.1, 105.3, 64.9, 56.8, 67.6, 78.4);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'F', N'4', N'4 años', 8, NULL, NULL, 4, 77.6, 45.3, 90.7, 54.5, 103.8, 63.7, 56.1, 66.6, 77.1);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'F', N'5', N'5 años', 9, NULL, NULL, 5, 83.5, 47.4, 94.1, 57.3, 104.7, 67.2, 59.4, 69.6, 79.7);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'F', N'6', N'6 años', 10, NULL, NULL, 6, 84.9, 49.1, 95.5, 59.3, 106.1, 69.5, 61.1, 71.4, 81.7);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'F', N'7', N'7 años', 11, NULL, NULL, 7, 86.1, 49.4, 96.4, 59.7, 106.7, 70.0, 61.6, 71.9, 82.2);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'F', N'8', N'8 años', 12, NULL, NULL, 8, 88.0, 50.9, 98.3, 61.0, 108.6, 71.1, 63.3, 73.4, 83.6);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'F', N'9', N'9 años', 13, NULL, NULL, 9, 89.4, 52.5, 100.2, 62.7, 111.0, 72.9, 64.8, 75.2, 85.6);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'F', N'10', N'10 años', 14, NULL, NULL, 10, 90.9, 53.2, 101.8, 63.1, 112.7, 73.0, 65.8, 76.1, 86.2);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'F', N'11', N'11 años', 15, NULL, NULL, 11, 93.5, 54.4, 104.6, 64.5, 115.7, 74.6, 67.4, 77.9, 88.3);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'F', N'12', N'12 años', 16, NULL, NULL, 12, 96.0, 57.4, 107.5, 67.1, 119.0, 76.8, 70.3, 80.6, 90.7);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'F', N'13', N'13 años', 17, NULL, NULL, 13, 95.1, 56.7, 107.2, 67.4, 119.3, 78.1, 69.5, 80.7, 91.8);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'F', N'14', N'14 años', 18, NULL, NULL, 14, 96.0, 57.0, 107.8, 67.6, 119.6, 78.2, 70.1, 81.1, 92.1);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'F', N'15', N'15 años', 19, NULL, NULL, 15, 96.1, 56.0, 107.5, 66.2, 118.9, 76.4, 69.4, 80.1, 90.6);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'F', N'16', N'16 años', 20, NULL, NULL, 16, 97.9, 56.3, 109.1, 67.0, 120.3, 77.7, 70.2, 81.1, 91.9);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'F', N'17', N'17 años', 21, NULL, NULL, 17, 98.8, 57.5, 109.9, 67.6, 121.0, 77.7, 71.3, 81.7, 92.1);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'F', N'18', N'18 años', 22, NULL, NULL, 18, 99.1, 57.0, 110.0, 67.4, 120.9, 77.8, 71.1, 81.6, 92.2);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'M', N'<7d', N'<7 días', 1, 0, 7, NULL, 63.1, 42.2, 72.5, 51.1, 82.3, 60.0, 49.2, 58.3, 67.4);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'M', N'8-30d', N'8–30 días', 2, 8, 30, NULL, 79.9, 39.1, 82.0, 50.3, 93.1, 61.5, 52.7, 60.9, 72.1);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'M', N'1-5m', N'1–5 meses', 3, 31, 180, NULL, 81.8, 36.6, 93.0, 47.8, 105.9, 59.0, 51.1, 62.9, 74.6);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'M', N'6-11m', N'6–11 meses', 4, 181, 364, NULL, 80.6, 43.3, 95.4, 53.3, 110.2, 63.2, 55.8, 67.3, 78.9);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'M', N'1', N'1 año', 5, NULL, NULL, 1, 81.4, 44.0, 93.6, 53.0, 105.8, 62.0, 56.5, 66.5, 76.6);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'M', N'2', N'2 años', 6, NULL, NULL, 2, 84.2, 47.9, 95.0, 56.5, 105.8, 65.1, 60.1, 69.3, 78.7);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'M', N'3', N'3 años', 7, NULL, NULL, 3, 80.8, 44.9, 93.5, 54.3, 106.2, 63.7, 56.9, 67.4, 77.9);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'M', N'4', N'4 años', 8, NULL, NULL, 4, 78.7, 44.5, 90.8, 53.9, 102.9, 63.3, 55.9, 66.2, 76.5);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'M', N'5', N'5 años', 9, NULL, NULL, 5, 83.4, 47.7, 94.3, 57.4, 105.2, 67.1, 59.6, 69.7, 79.8);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'M', N'6', N'6 años', 10, NULL, NULL, 6, 86.1, 48.5, 96.2, 58.5, 106.3, 68.5, 61.1, 71.1, 81.1);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'M', N'7', N'7 años', 11, NULL, NULL, 7, 87.4, 50.5, 97.8, 60.7, 108.2, 70.9, 62.8, 73.1, 83.3);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'M', N'8', N'8 años', 12, NULL, NULL, 8, 88.7, 51.6, 98.7, 61.6, 108.7, 71.6, 64.1, 74.1, 84.1);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'M', N'9', N'9 años', 13, NULL, NULL, 9, 90.6, 52.6, 100.7, 62.6, 110.1, 72.6, 65.3, 75.3, 85.1);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'M', N'10', N'10 años', 14, NULL, NULL, 10, 91.4, 54.1, 101.9, 63.6, 112.4, 73.1, 66.5, 76.4, 86.2);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'M', N'11', N'11 años', 15, NULL, NULL, 11, 92.4, 53.6, 103.2, 63.4, 114.0, 73.2, 66.5, 76.7, 86.8);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'M', N'12', N'12 años', 16, NULL, NULL, 12, 95.0, 55.8, 105.8, 65.6, 116.6, 75.4, 68.9, 79.1, 88.9);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'M', N'13', N'13 años', 17, NULL, NULL, 13, 95.2, 54.7, 107.8, 65.5, 120.4, 76.3, 68.2, 79.6, 91.1);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'M', N'14', N'14 años', 18, NULL, NULL, 14, 97.2, 55.3, 110.1, 66.2, 123.0, 77.1, 69.3, 80.8, 92.4);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'M', N'15', N'15 años', 19, NULL, NULL, 15, 100.5, 55.2, 113.0, 66.2, 125.5, 77.2, 70.3, 81.8, 93.3);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'M', N'16', N'16 años', 20, NULL, NULL, 16, 102.4, 56.3, 114.7, 67.4, 127.0, 78.5, 71.7, 83.2, 94.7);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'M', N'17', N'17 años', 21, NULL, NULL, 17, 105.4, 59.8, 117.6, 70.2, 129.8, 80.6, 75.1, 86.1, 97.1);
INSERT INTO dbo.DENGUE_REF_PA_ANEXO12 (sexo, codigo_edad, etiqueta_edad, orden, edad_dias_min, edad_dias_max, edad_anios_entero, pas_min, pad_min, pas_med, pad_med, pas_max, pad_max, pam_min, pam_med, pam_max) VALUES (N'M', N'18', N'18 años', 22, NULL, NULL, 18, 106.3, 61.8, 118.7, 71.9, 131.1, 82.0, 76.6, 87.5, 98.4);

INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (1, 5, 77.2, 85.0, 98.0, 102.0, 114.0, 40.0, 52.0, 54.0, 66.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (1, 10, 78.3, 85.0, 99.0, 102.0, 114.0, 40.0, 52.0, 54.0, 66.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (1, 25, 80.2, 86.0, 99.0, 103.0, 115.0, 40.0, 53.0, 55.0, 67.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (1, 50, 82.4, 86.0, 100.0, 103.0, 115.0, 41.0, 53.0, 55.0, 67.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (1, 75, 84.6, 87.0, 100.0, 104.0, 116.0, 41.0, 54.0, 56.0, 68.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (1, 90, 86.7, 88.0, 101.0, 105.0, 117.0, 42.0, 54.0, 57.0, 69.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (1, 95, 87.9, 88.0, 101.0, 105.0, 117.0, 42.0, 54.0, 57.0, 69.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (2, 5, 86.1, 87.0, 100.0, 104.0, 116.0, 43.0, 55.0, 57.0, 69.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (2, 10, 87.4, 87.0, 100.0, 105.0, 117.0, 43.0, 55.0, 58.0, 70.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (2, 25, 89.6, 88.0, 101.0, 105.0, 117.0, 44.0, 56.0, 58.0, 70.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (2, 50, 92.1, 89.0, 102.0, 106.0, 118.0, 44.0, 56.0, 59.0, 71.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (2, 75, 94.7, 89.0, 103.0, 107.0, 119.0, 45.0, 57.0, 60.0, 72.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (2, 90, 97.1, 90.0, 103.0, 107.0, 119.0, 46.0, 58.0, 61.0, 73.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (2, 95, 98.5, 91.0, 104.0, 108.0, 120.0, 46.0, 58.0, 61.0, 73.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (3, 5, 92.5, 88.0, 101.0, 106.0, 118.0, 45.0, 58.0, 60.0, 72.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (3, 10, 93.9, 89.0, 102.0, 106.0, 118.0, 46.0, 58.0, 61.0, 73.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (3, 25, 96.3, 89.0, 102.0, 107.0, 119.0, 46.0, 59.0, 61.0, 73.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (3, 50, 99.0, 90.0, 103.0, 107.0, 119.0, 47.0, 59.0, 62.0, 74.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (3, 75, 101.8, 91.0, 104.0, 108.0, 120.0, 48.0, 60.0, 63.0, 75.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (3, 90, 104.3, 92.0, 105.0, 109.0, 121.0, 49.0, 61.0, 64.0, 76.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (3, 95, 105.8, 92.0, 105.0, 109.0, 121.0, 49.0, 61.0, 64.0, 76.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (4, 5, 98.5, 90.0, 102.0, 107.0, 119.0, 48.0, 60.0, 63.0, 75.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (4, 10, 100.2, 90.0, 103.0, 107.0, 119.0, 49.0, 61.0, 64.0, 76.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (4, 25, 102.9, 91.0, 104.0, 108.0, 120.0, 49.0, 62.0, 65.0, 77.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (4, 50, 105.9, 92.0, 105.0, 108.0, 120.0, 50.0, 62.0, 66.0, 78.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (4, 75, 108.9, 93.0, 105.0, 109.0, 121.0, 51.0, 63.0, 67.0, 79.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (4, 90, 111.5, 94.0, 106.0, 110.0, 122.0, 52.0, 64.0, 67.0, 79.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (4, 95, 113.2, 94.0, 107.0, 110.0, 122.0, 52.0, 64.0, 68.0, 80.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (5, 5, 104.4, 91.0, 103.0, 107.0, 119.0, 51.0, 63.0, 66.0, 78.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (5, 10, 106.2, 92.0, 104.0, 108.0, 120.0, 51.0, 64.0, 67.0, 79.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (5, 25, 109.1, 93.0, 105.0, 109.0, 121.0, 52.0, 65.0, 68.0, 80.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (5, 50, 112.4, 94.0, 106.0, 109.0, 121.0, 53.0, 65.0, 69.0, 81.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (5, 75, 115.7, 95.0, 107.0, 110.0, 122.0, 54.0, 66.0, 70.0, 82.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (5, 90, 118.6, 96.0, 108.0, 111.0, 123.0, 55.0, 67.0, 70.0, 82.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (5, 95, 120.3, 96.0, 108.0, 112.0, 124.0, 55.0, 67.0, 71.0, 83.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (6, 5, 110.3, 93.0, 105.0, 108.0, 120.0, 54.0, 66.0, 69.0, 81.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (6, 10, 112.2, 93.0, 105.0, 109.0, 121.0, 54.0, 66.0, 70.0, 82.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (6, 25, 115.3, 94.0, 106.0, 110.0, 122.0, 55.0, 67.0, 70.0, 82.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (6, 50, 118.9, 95.0, 107.0, 111.0, 123.0, 56.0, 68.0, 71.0, 83.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (6, 75, 122.4, 96.0, 109.0, 112.0, 124.0, 57.0, 68.0, 72.0, 84.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (6, 90, 125.6, 97.0, 110.0, 113.0, 125.0, 57.0, 69.0, 72.0, 84.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (6, 95, 127.5, 98.0, 110.0, 114.0, 126.0, 58.0, 69.0, 73.0, 85.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (7, 5, 116.1, 94.0, 106.0, 110.0, 122.0, 56.0, 68.0, 71.0, 83.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (7, 10, 118.0, 94.0, 107.0, 110.0, 122.0, 56.0, 68.0, 71.0, 83.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (7, 25, 121.4, 95.0, 108.0, 111.0, 123.0, 57.0, 69.0, 72.0, 84.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (7, 50, 125.1, 97.0, 109.0, 112.0, 124.0, 58.0, 70.0, 73.0, 85.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (7, 75, 128.9, 98.0, 110.0, 114.0, 126.0, 58.0, 70.0, 73.0, 85.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (7, 90, 132.4, 98.0, 111.0, 115.0, 127.0, 59.0, 71.0, 74.0, 86.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (7, 95, 134.5, 99.0, 111.0, 116.0, 128.0, 59.0, 71.0, 74.0, 86.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (8, 5, 121.4, 95.0, 107.0, 111.0, 123.0, 57.0, 69.0, 72.0, 84.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (8, 10, 123.5, 96.0, 108.0, 112.0, 124.0, 57.0, 70.0, 73.0, 85.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (8, 25, 127.0, 97.0, 109.0, 112.0, 124.0, 58.0, 70.0, 73.0, 85.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (8, 50, 131.0, 98.0, 110.0, 114.0, 126.0, 59.0, 71.0, 74.0, 86.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (8, 75, 135.1, 99.0, 111.0, 115.0, 127.0, 59.0, 72.0, 75.0, 87.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (8, 90, 138.8, 99.0, 112.0, 116.0, 128.0, 60.0, 72.0, 75.0, 87.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (8, 95, 141.0, 100.0, 112.0, 117.0, 129.0, 60.0, 73.0, 75.0, 87.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (9, 5, 126.0, 96.0, 107.0, 112.0, 124.0, 57.0, 70.0, 74.0, 86.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (9, 10, 128.3, 97.0, 108.0, 112.0, 124.0, 58.0, 71.0, 74.0, 86.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (9, 25, 132.1, 98.0, 109.0, 113.0, 125.0, 59.0, 72.0, 75.0, 87.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (9, 50, 136.3, 99.0, 110.0, 115.0, 127.0, 60.0, 73.0, 76.0, 88.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (9, 75, 140.7, 100.0, 112.0, 116.0, 128.0, 61.0, 74.0, 76.0, 88.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (9, 90, 144.7, 101.0, 113.0, 118.0, 130.0, 62.0, 74.0, 77.0, 89.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (9, 95, 147.1, 101.0, 114.0, 119.0, 131.0, 62.0, 74.0, 77.0, 89.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (10, 5, 130.2, 97.0, 108.0, 112.0, 124.0, 59.0, 72.0, 76.0, 88.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (10, 10, 132.7, 98.0, 109.0, 113.0, 125.0, 60.0, 73.0, 76.0, 88.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (10, 25, 136.7, 99.0, 111.0, 114.0, 126.0, 61.0, 74.0, 77.0, 89.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (10, 50, 141.3, 100.0, 112.0, 116.0, 128.0, 62.0, 74.0, 77.0, 89.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (10, 75, 145.9, 101.0, 113.0, 118.0, 130.0, 63.0, 75.0, 78.0, 90.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (10, 90, 150.1, 102.0, 115.0, 120.0, 132.0, 63.0, 75.0, 78.0, 90.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (10, 95, 152.7, 103.0, 116.0, 121.0, 133.0, 64.0, 76.0, 78.0, 90.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (11, 5, 134.7, 99.0, 110.0, 114.0, 126.0, 61.0, 74.0, 77.0, 89.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (11, 10, 137.3, 99.0, 111.0, 114.0, 126.0, 61.0, 74.0, 78.0, 90.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (11, 25, 141.5, 101.0, 112.0, 116.0, 128.0, 62.0, 75.0, 78.0, 90.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (11, 50, 146.4, 102.0, 114.0, 118.0, 130.0, 63.0, 75.0, 78.0, 90.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (11, 75, 151.3, 103.0, 116.0, 120.0, 132.0, 63.0, 75.0, 78.0, 90.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (11, 90, 155.8, 104.0, 117.0, 123.0, 135.0, 63.0, 76.0, 78.0, 90.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (11, 95, 158.6, 106.0, 118.0, 124.0, 136.0, 63.0, 76.0, 78.0, 90.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (12, 5, 140.3, 101.0, 113.0, 116.0, 128.0, 61.0, 75.0, 78.0, 90.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (12, 10, 143.0, 101.0, 114.0, 117.0, 129.0, 62.0, 75.0, 78.0, 90.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (12, 25, 147.5, 102.0, 115.0, 118.0, 130.0, 62.0, 75.0, 78.0, 90.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (12, 50, 152.7, 104.0, 117.0, 121.0, 133.0, 62.0, 75.0, 78.0, 90.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (12, 75, 157.9, 106.0, 119.0, 124.0, 136.0, 62.0, 75.0, 78.0, 90.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (12, 90, 162.6, 108.0, 121.0, 126.0, 138.0, 63.0, 76.0, 79.0, 91.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (12, 95, 165.5, 109.0, 122.0, 128.0, 140.0, 63.0, 76.0, 79.0, 91.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (13, 5, 147.0, 103.0, 115.0, 119.0, 131.0, 61.0, 74.0, 78.0, 90.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (13, 10, 150.0, 104.0, 116.0, 120.0, 132.0, 60.0, 74.0, 78.0, 90.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (13, 25, 154.9, 105.0, 118.0, 122.0, 134.0, 61.0, 74.0, 78.0, 90.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (13, 50, 160.3, 108.0, 121.0, 125.0, 137.0, 62.0, 75.0, 78.0, 90.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (13, 75, 165.7, 110.0, 124.0, 128.0, 140.0, 63.0, 76.0, 80.0, 92.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (13, 90, 170.5, 111.0, 126.0, 130.0, 142.0, 64.0, 77.0, 81.0, 93.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (13, 95, 173.4, 112.0, 126.0, 131.0, 143.0, 65.0, 77.0, 81.0, 93.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (14, 5, 153.8, 105.0, 119.0, 123.0, 135.0, 60.0, 74.0, 77.0, 89.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (14, 10, 156.9, 106.0, 120.0, 125.0, 137.0, 60.0, 74.0, 78.0, 90.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (14, 25, 162.0, 109.0, 123.0, 127.0, 139.0, 62.0, 75.0, 79.0, 91.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (14, 50, 167.5, 111.0, 126.0, 130.0, 142.0, 64.0, 77.0, 81.0, 93.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (14, 75, 172.7, 112.0, 127.0, 132.0, 144.0, 65.0, 78.0, 82.0, 94.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (14, 90, 177.4, 113.0, 128.0, 133.0, 145.0, 66.0, 79.0, 83.0, 95.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (14, 95, 180.1, 113.0, 129.0, 134.0, 146.0, 67.0, 80.0, 84.0, 96.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (15, 5, 159.0, 108.0, 123.0, 127.0, 139.0, 61.0, 75.0, 78.0, 90.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (15, 10, 162.0, 110.0, 124.0, 129.0, 141.0, 62.0, 76.0, 79.0, 91.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (15, 25, 166.9, 112.0, 126.0, 131.0, 143.0, 64.0, 78.0, 81.0, 93.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (15, 50, 172.2, 113.0, 128.0, 132.0, 144.0, 65.0, 79.0, 83.0, 95.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (15, 75, 177.2, 114.0, 129.0, 134.0, 146.0, 66.0, 80.0, 84.0, 96.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (15, 90, 181.6, 114.0, 130.0, 135.0, 147.0, 67.0, 81.0, 85.0, 97.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (15, 95, 184.2, 114.0, 130.0, 135.0, 147.0, 68.0, 81.0, 85.0, 97.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (16, 5, 162.1, 111.0, 126.0, 130.0, 142.0, 63.0, 77.0, 80.0, 92.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (16, 10, 165.0, 112.0, 127.0, 131.0, 143.0, 64.0, 78.0, 81.0, 93.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (16, 25, 169.6, 114.0, 128.0, 133.0, 145.0, 66.0, 79.0, 83.0, 95.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (16, 50, 174.6, 115.0, 129.0, 134.0, 146.0, 67.0, 80.0, 84.0, 96.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (16, 75, 179.5, 115.0, 131.0, 135.0, 147.0, 68.0, 81.0, 85.0, 97.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (16, 90, 183.8, 116.0, 131.0, 136.0, 148.0, 69.0, 82.0, 86.0, 98.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (16, 95, 186.4, 116.0, 132.0, 137.0, 149.0, 69.0, 82.0, 86.0, 98.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (17, 5, 163.8, 114.0, 128.0, 132.0, 144.0, 65.0, 78.0, 81.0, 93.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (17, 10, 166.5, 115.0, 129.0, 133.0, 145.0, 66.0, 79.0, 82.0, 94.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (17, 25, 170.9, 116.0, 130.0, 134.0, 146.0, 67.0, 80.0, 84.0, 96.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (17, 50, 175.8, 117.0, 131.0, 135.0, 147.0, 68.0, 81.0, 85.0, 97.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (17, 75, 180.7, 117.0, 132.0, 137.0, 149.0, 69.0, 82.0, 86.0, 98.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (17, 90, 184.9, 118.0, 133.0, 138.0, 150.0, 70.0, 82.0, 86.0, 98.0);
INSERT INTO dbo.DENGUE_REF_PA_TABLA20 (edad_anios, percentil_talla, talla_cm, pas_p50, pas_p90, pas_p95, pas_p95_mas_12, pad_p50, pad_p90, pad_p95, pad_p95_mas_12) VALUES (17, 95, 187.5, 118.0, 134.0, 138.0, 150.0, 70.0, 83.0, 87.0, 99.0);

INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 0, -0.3053, 13.4069, 0.0956, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 1, 0.2708, 14.9441, 0.09027, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 2, 0.1118, 16.3195, 0.08677, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 3, 0.0068, 16.8987, 0.08495, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 4, -0.0727, 17.1579, 0.08378, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 5, -0.137, 17.2919, 0.08296, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 6, -0.1913, 17.3422, 0.08234, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 7, -0.2385, 17.3288, 0.08183, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 8, -0.2802, 17.2647, 0.0814, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 9, -0.3176, 17.1662, 0.08102, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 10, -0.3516, 17.0488, 0.08068, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 11, -0.3828, 16.9239, 0.08037, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 12, -0.4115, 16.7981, 0.08009, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 13, -0.4382, 16.6743, 0.07982, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 14, -0.463, 16.5548, 0.07958, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 15, -0.4863, 16.4409, 0.07935, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 16, -0.5082, 16.3335, 0.07913, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 17, -0.5289, 16.2329, 0.07892, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 18, -0.5484, 16.1392, 0.07873, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 19, -0.5669, 16.0528, 0.07854, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 20, -0.5846, 15.9743, 0.07836, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 21, -0.6014, 15.9039, 0.07818, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 22, -0.6174, 15.8412, 0.07802, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 23, -0.6328, 15.7852, 0.07786, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 24, -0.6187, 16.0189, 0.07785, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 25, -0.584, 15.98, 0.07792, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 26, -0.5497, 15.9414, 0.078, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 27, -0.5166, 15.9036, 0.07808, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 28, -0.485, 15.8667, 0.07818, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 29, -0.4552, 15.8306, 0.07829, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 30, -0.4274, 15.7953, 0.07841, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 31, -0.4016, 15.7606, 0.07854, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 32, -0.3782, 15.7267, 0.07867, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 33, -0.3572, 15.6934, 0.07882, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 34, -0.3388, 15.661, 0.07897, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 35, -0.3231, 15.6294, 0.07914, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 36, -0.3101, 15.5988, 0.07931, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 37, -0.3, 15.5693, 0.0795, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 38, -0.2927, 15.541, 0.07969, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 39, -0.2884, 15.514, 0.0799, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 40, -0.2869, 15.4885, 0.08012, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 41, -0.2881, 15.4645, 0.08036, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 42, -0.2919, 15.442, 0.08061, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 43, -0.2981, 15.421, 0.08087, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 44, -0.3067, 15.4013, 0.08115, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 45, -0.3174, 15.3827, 0.08144, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 46, -0.3303, 15.3652, 0.08174, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 47, -0.3452, 15.3485, 0.08205, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 48, -0.3622, 15.3326, 0.08238, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 49, -0.3811, 15.3174, 0.08272, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 50, -0.4019, 15.3029, 0.08307, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 51, -0.4245, 15.2891, 0.08343, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 52, -0.4488, 15.2759, 0.0838, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 53, -0.4747, 15.2633, 0.08418, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 54, -0.5019, 15.2514, 0.08457, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 55, -0.5303, 15.24, 0.08496, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 56, -0.5599, 15.2291, 0.08536, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 57, -0.5905, 15.2188, 0.08577, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 58, -0.6223, 15.2091, 0.08617, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 59, -0.6552, 15.2, 0.08659, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 60, -0.6892, 15.1916, 0.087, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 61, -0.7387, 15.2641, 0.0839, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 62, -0.7621, 15.2616, 0.08414, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 63, -0.7856, 15.2604, 0.08439, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 64, -0.8089, 15.2605, 0.08464, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 65, -0.8322, 15.2619, 0.0849, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 66, -0.8554, 15.2645, 0.08516, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 67, -0.8785, 15.2684, 0.08543, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 68, -0.9015, 15.2737, 0.0857, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 69, -0.9243, 15.2801, 0.08597, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 70, -0.9471, 15.2877, 0.08625, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 71, -0.9697, 15.2965, 0.08653, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 72, -0.9921, 15.3062, 0.08682, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 73, -1.0144, 15.3169, 0.08711, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 74, -1.0365, 15.3285, 0.08741, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 75, -1.0584, 15.3408, 0.08771, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 76, -1.0801, 15.354, 0.08802, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 77, -1.1017, 15.3679, 0.08833, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 78, -1.123, 15.3825, 0.08865, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 79, -1.1441, 15.3978, 0.08898, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 80, -1.1649, 15.4137, 0.08931, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 81, -1.1856, 15.4302, 0.08964, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 82, -1.206, 15.4473, 0.08998, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 83, -1.2261, 15.465, 0.09033, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 84, -1.246, 15.4832, 0.09068, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 85, -1.2656, 15.5019, 0.09103, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 86, -1.2849, 15.521, 0.09139, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 87, -1.304, 15.5407, 0.09176, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 88, -1.3228, 15.5608, 0.09213, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 89, -1.3414, 15.5814, 0.09251, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 90, -1.3596, 15.6023, 0.09289, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 91, -1.3776, 15.6237, 0.09327, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 92, -1.3953, 15.6455, 0.09366, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 93, -1.4126, 15.6677, 0.09406, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 94, -1.4297, 15.6903, 0.09445, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 95, -1.4464, 15.7133, 0.09486, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 96, -1.4629, 15.7368, 0.09526, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 97, -1.479, 15.7606, 0.09567, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 98, -1.4947, 15.7848, 0.09609, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 99, -1.5101, 15.8094, 0.09651, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 100, -1.5252, 15.8344, 0.09693, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 101, -1.5399, 15.8597, 0.09735, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 102, -1.5542, 15.8855, 0.09778, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 103, -1.5681, 15.9116, 0.09821, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 104, -1.5817, 15.9381, 0.09864, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 105, -1.5948, 15.9651, 0.09907, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 106, -1.6076, 15.9925, 0.09951, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 107, -1.6199, 16.0205, 0.09994, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 108, -1.6318, 16.049, 0.10038, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 109, -1.6433, 16.0781, 0.10082, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 110, -1.6544, 16.1078, 0.10126, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 111, -1.6651, 16.1381, 0.1017, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 112, -1.6753, 16.1692, 0.10214, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 113, -1.6851, 16.2009, 0.10259, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 114, -1.6944, 16.2333, 0.10303, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 115, -1.7032, 16.2665, 0.10347, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 116, -1.7116, 16.3004, 0.10391, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 117, -1.7196, 16.3351, 0.10435, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 118, -1.7271, 16.3704, 0.10478, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 119, -1.7341, 16.4065, 0.10522, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 120, -1.7407, 16.4433, 0.10566, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 121, -1.7468, 16.4807, 0.10609, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 122, -1.7525, 16.5189, 0.10652, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 123, -1.7578, 16.5578, 0.10695, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 124, -1.7626, 16.5974, 0.10738, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 125, -1.767, 16.6376, 0.1078, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 126, -1.771, 16.6786, 0.10823, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 127, -1.7745, 16.7203, 0.10865, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 128, -1.7777, 16.7628, 0.10906, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 129, -1.7804, 16.8059, 0.10948, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 130, -1.7828, 16.8497, 0.10989, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 131, -1.7847, 16.8941, 0.1103, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 132, -1.7862, 16.9392, 0.1107, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 133, -1.7873, 16.985, 0.1111, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 134, -1.7881, 17.0314, 0.1115, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 135, -1.7884, 17.0784, 0.11189, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 136, -1.7884, 17.1262, 0.11228, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 137, -1.788, 17.1746, 0.11266, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 138, -1.7873, 17.2236, 0.11304, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 139, -1.7861, 17.2734, 0.11342, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 140, -1.7846, 17.324, 0.11379, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 141, -1.7828, 17.3752, 0.11415, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 142, -1.7806, 17.4272, 0.11451, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 143, -1.778, 17.4799, 0.11487, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 144, -1.7751, 17.5334, 0.11522, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 145, -1.7719, 17.5877, 0.11556, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 146, -1.7684, 17.6427, 0.1159, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 147, -1.7645, 17.6985, 0.11623, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 148, -1.7604, 17.7551, 0.11656, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 149, -1.7559, 17.8124, 0.11688, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 150, -1.7511, 17.8704, 0.1172, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 151, -1.7461, 17.9292, 0.11751, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 152, -1.7408, 17.9887, 0.11781, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 153, -1.7352, 18.0488, 0.11811, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 154, -1.7293, 18.1096, 0.11841, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 155, -1.7232, 18.171, 0.11869, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 156, -1.7168, 18.233, 0.11898, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 157, -1.7102, 18.2955, 0.11925, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 158, -1.7033, 18.3586, 0.11952, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 159, -1.6962, 18.4221, 0.11979, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 160, -1.6888, 18.486, 0.12005, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 161, -1.6811, 18.5502, 0.1203, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 162, -1.6732, 18.6148, 0.12055, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 163, -1.6651, 18.6795, 0.12079, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 164, -1.6568, 18.7445, 0.12102, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 165, -1.6482, 18.8095, 0.12125, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 166, -1.6394, 18.8746, 0.12148, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 167, -1.6304, 18.9398, 0.1217, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 168, -1.6211, 19.005, 0.12191, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 169, -1.6116, 19.0701, 0.12212, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 170, -1.602, 19.1351, 0.12233, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 171, -1.5921, 19.2, 0.12253, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 172, -1.5821, 19.2648, 0.12272, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 173, -1.5719, 19.3294, 0.12291, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 174, -1.5615, 19.3937, 0.1231, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 175, -1.551, 19.4578, 0.12328, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 176, -1.5403, 19.5217, 0.12346, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 177, -1.5294, 19.5853, 0.12363, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 178, -1.5185, 19.6486, 0.1238, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 179, -1.5074, 19.7117, 0.12396, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 180, -1.4961, 19.7744, 0.12412, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 181, -1.4848, 19.8367, 0.12428, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 182, -1.4733, 19.8987, 0.12443, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 183, -1.4617, 19.9603, 0.12458, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 184, -1.45, 20.0215, 0.12473, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 185, -1.4382, 20.0823, 0.12487, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 186, -1.4263, 20.1427, 0.12501, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 187, -1.4143, 20.2026, 0.12514, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 188, -1.4022, 20.2621, 0.12528, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 189, -1.39, 20.3211, 0.12541, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 190, -1.3777, 20.3796, 0.12554, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 191, -1.3653, 20.4376, 0.12567, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 192, -1.3529, 20.4951, 0.12579, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 193, -1.3403, 20.5521, 0.12591, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 194, -1.3277, 20.6085, 0.12603, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 195, -1.3149, 20.6644, 0.12615, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 196, -1.3021, 20.7197, 0.12627, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 197, -1.2892, 20.7745, 0.12638, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 198, -1.2762, 20.8287, 0.1265, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 199, -1.2631, 20.8824, 0.12661, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 200, -1.2499, 20.9355, 0.12672, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 201, -1.2366, 20.9881, 0.12683, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 202, -1.2233, 21.04, 0.12694, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 203, -1.2098, 21.0914, 0.12704, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 204, -1.1962, 21.1423, 0.12715, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 205, -1.1826, 21.1925, 0.12726, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 206, -1.1688, 21.2423, 0.12736, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 207, -1.155, 21.2914, 0.12746, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 208, -1.141, 21.34, 0.12756, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 209, -1.127, 21.388, 0.12767, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 210, -1.1129, 21.4354, 0.12777, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 211, -1.0986, 21.4822, 0.12787, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 212, -1.0843, 21.5285, 0.12797, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 213, -1.0699, 21.5742, 0.12807, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 214, -1.0553, 21.6193, 0.12816, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 215, -1.0407, 21.6638, 0.12826, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 216, -1.026, 21.7077, 0.12836, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 217, -1.0112, 21.751, 0.12845, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 218, -0.9962, 21.7937, 0.12855, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 219, -0.9812, 21.8358, 0.12864, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 220, -0.9661, 21.8773, 0.12874, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 221, -0.9509, 21.9182, 0.12883, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 222, -0.9356, 21.9585, 0.12893, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 223, -0.9202, 21.9982, 0.12902, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 224, -0.9048, 22.0374, 0.12911, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 225, -0.8892, 22.076, 0.1292, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 226, -0.8735, 22.114, 0.1293, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 227, -0.8578, 22.1514, 0.12939, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'M', 228, -0.8419, 22.1883, 0.12948, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 0, -0.0631, 13.3363, 0.09272, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 1, 0.3448, 14.5679, 0.09556, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 2, 0.1749, 15.7679, 0.09371, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 3, 0.0643, 16.3574, 0.09254, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 4, -0.0191, 16.6703, 0.09166, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 5, -0.0864, 16.8386, 0.09096, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 6, -0.1429, 16.9083, 0.09036, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 7, -0.1916, 16.902, 0.08984, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 8, -0.2344, 16.8404, 0.08939, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 9, -0.2725, 16.7406, 0.08898, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 10, -0.3068, 16.6184, 0.08861, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 11, -0.3381, 16.4875, 0.08828, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 12, -0.3667, 16.3568, 0.08797, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 13, -0.3932, 16.2311, 0.08768, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 14, -0.4177, 16.1128, 0.08741, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 15, -0.4407, 16.0028, 0.08716, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 16, -0.4623, 15.9017, 0.08693, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 17, -0.4825, 15.8096, 0.08671, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 18, -0.5017, 15.7263, 0.0865, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 19, -0.5199, 15.6517, 0.0863, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 20, -0.5372, 15.5855, 0.08612, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 21, -0.5537, 15.5278, 0.08594, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 22, -0.5695, 15.4787, 0.08577, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 23, -0.5846, 15.438, 0.0856, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 24, -0.5684, 15.6881, 0.08454, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 25, -0.5684, 15.659, 0.08452, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 26, -0.5684, 15.6308, 0.08449, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 27, -0.5684, 15.6037, 0.08446, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 28, -0.5684, 15.5777, 0.08444, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 29, -0.5684, 15.5523, 0.08443, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 30, -0.5684, 15.5276, 0.08444, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 31, -0.5684, 15.5034, 0.08448, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 32, -0.5684, 15.4798, 0.08455, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 33, -0.5684, 15.4572, 0.08467, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 34, -0.5684, 15.4356, 0.08484, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 35, -0.5684, 15.4155, 0.08506, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 36, -0.5684, 15.3968, 0.08535, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 37, -0.5684, 15.3796, 0.08569, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 38, -0.5684, 15.3638, 0.08609, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 39, -0.5684, 15.3493, 0.08654, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 40, -0.5684, 15.3358, 0.08704, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 41, -0.5684, 15.3233, 0.08757, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 42, -0.5684, 15.3116, 0.08813, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 43, -0.5684, 15.3007, 0.08872, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 44, -0.5684, 15.2905, 0.08931, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 45, -0.5684, 15.2814, 0.08991, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 46, -0.5684, 15.2732, 0.09051, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 47, -0.5684, 15.2661, 0.0911, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 48, -0.5684, 15.2602, 0.09168, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 49, -0.5684, 15.2556, 0.09227, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 50, -0.5684, 15.2523, 0.09286, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 51, -0.5684, 15.2503, 0.09345, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 52, -0.5684, 15.2496, 0.09403, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 53, -0.5684, 15.2502, 0.0946, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 54, -0.5684, 15.2519, 0.09515, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 55, -0.5684, 15.2544, 0.09568, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 56, -0.5684, 15.2575, 0.09618, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 57, -0.5684, 15.2612, 0.09665, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 58, -0.5684, 15.2653, 0.09709, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 59, -0.5684, 15.2698, 0.0975, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 60, -0.5684, 15.2747, 0.09789, N'Patrones OMS 2006 (0–5 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 61, -0.8886, 15.2441, 0.09692, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 62, -0.9068, 15.2434, 0.09738, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 63, -0.9248, 15.2433, 0.09783, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 64, -0.9427, 15.2438, 0.09829, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 65, -0.9605, 15.2448, 0.09875, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 66, -0.978, 15.2464, 0.0992, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 67, -0.9954, 15.2487, 0.09966, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 68, -1.0126, 15.2516, 0.10012, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 69, -1.0296, 15.2551, 0.10058, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 70, -1.0464, 15.2592, 0.10104, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 71, -1.063, 15.2641, 0.10149, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 72, -1.0794, 15.2697, 0.10195, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 73, -1.0956, 15.276, 0.10241, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 74, -1.1115, 15.2831, 0.10287, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 75, -1.1272, 15.2911, 0.10333, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 76, -1.1427, 15.2998, 0.10379, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 77, -1.1579, 15.3095, 0.10425, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 78, -1.1728, 15.32, 0.10471, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 79, -1.1875, 15.3314, 0.10517, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 80, -1.2019, 15.3439, 0.10562, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 81, -1.216, 15.3572, 0.10608, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 82, -1.2298, 15.3717, 0.10654, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 83, -1.2433, 15.3871, 0.107, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 84, -1.2565, 15.4036, 0.10746, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 85, -1.2693, 15.4211, 0.10792, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 86, -1.2819, 15.4397, 0.10837, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 87, -1.2941, 15.4593, 0.10883, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 88, -1.306, 15.4798, 0.10929, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 89, -1.3175, 15.5014, 0.10974, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 90, -1.3287, 15.524, 0.1102, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 91, -1.3395, 15.5476, 0.11065, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 92, -1.3499, 15.5723, 0.1111, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 93, -1.36, 15.5979, 0.11156, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 94, -1.3697, 15.6246, 0.11201, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 95, -1.379, 15.6523, 0.11246, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 96, -1.388, 15.681, 0.11291, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 97, -1.3966, 15.7107, 0.11335, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 98, -1.4047, 15.7415, 0.1138, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 99, -1.4125, 15.7732, 0.11424, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 100, -1.4199, 15.8058, 0.11469, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 101, -1.427, 15.8394, 0.11513, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 102, -1.4336, 15.8738, 0.11557, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 103, -1.4398, 15.909, 0.11601, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 104, -1.4456, 15.9451, 0.11644, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 105, -1.4511, 15.9818, 0.11688, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 106, -1.4561, 16.0194, 0.11731, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 107, -1.4607, 16.0575, 0.11774, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 108, -1.465, 16.0964, 0.11816, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 109, -1.4688, 16.1358, 0.11859, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 110, -1.4723, 16.1759, 0.11901, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 111, -1.4753, 16.2166, 0.11943, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 112, -1.478, 16.258, 0.11985, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 113, -1.4803, 16.2999, 0.12026, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 114, -1.4823, 16.3425, 0.12067, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 115, -1.4838, 16.3858, 0.12108, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 116, -1.485, 16.4298, 0.12148, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 117, -1.4859, 16.4746, 0.12188, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 118, -1.4864, 16.52, 0.12228, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 119, -1.4866, 16.5663, 0.12268, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 120, -1.4864, 16.6133, 0.12307, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 121, -1.4859, 16.6612, 0.12346, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 122, -1.4851, 16.71, 0.12384, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 123, -1.4839, 16.7595, 0.12422, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 124, -1.4825, 16.81, 0.1246, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 125, -1.4807, 16.8614, 0.12497, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 126, -1.4787, 16.9136, 0.12534, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 127, -1.4763, 16.9667, 0.12571, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 128, -1.4737, 17.0208, 0.12607, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 129, -1.4708, 17.0757, 0.12643, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 130, -1.4677, 17.1316, 0.12678, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 131, -1.4642, 17.1883, 0.12713, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 132, -1.4606, 17.2459, 0.12748, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 133, -1.4567, 17.3044, 0.12782, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 134, -1.4526, 17.3637, 0.12816, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 135, -1.4482, 17.4238, 0.12849, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 136, -1.4436, 17.4847, 0.12882, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 137, -1.4389, 17.5464, 0.12914, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 138, -1.4339, 17.6088, 0.12946, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 139, -1.4288, 17.6719, 0.12978, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 140, -1.4235, 17.7357, 0.13009, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 141, -1.418, 17.8001, 0.1304, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 142, -1.4123, 17.8651, 0.1307, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 143, -1.4065, 17.9306, 0.13099, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 144, -1.4006, 17.9966, 0.13129, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 145, -1.3945, 18.063, 0.13158, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 146, -1.3883, 18.1297, 0.13186, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 147, -1.3819, 18.1967, 0.13214, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 148, -1.3755, 18.2639, 0.13241, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 149, -1.3689, 18.3312, 0.13268, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 150, -1.3621, 18.3986, 0.13295, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 151, -1.3553, 18.466, 0.13321, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 152, -1.3483, 18.5333, 0.13347, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 153, -1.3413, 18.6006, 0.13372, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 154, -1.3341, 18.6677, 0.13397, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 155, -1.3269, 18.7346, 0.13421, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 156, -1.3195, 18.8012, 0.13445, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 157, -1.3121, 18.8675, 0.13469, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 158, -1.3046, 18.9335, 0.13492, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 159, -1.297, 18.9991, 0.13514, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 160, -1.2894, 19.0642, 0.13537, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 161, -1.2816, 19.1289, 0.13559, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 162, -1.2739, 19.1931, 0.1358, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 163, -1.2661, 19.2567, 0.13601, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 164, -1.2583, 19.3197, 0.13622, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 165, -1.2504, 19.382, 0.13642, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 166, -1.2425, 19.4437, 0.13662, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 167, -1.2345, 19.5045, 0.13681, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 168, -1.2266, 19.5647, 0.137, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 169, -1.2186, 19.624, 0.13719, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 170, -1.2107, 19.6824, 0.13738, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 171, -1.2027, 19.74, 0.13756, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 172, -1.1947, 19.7966, 0.13774, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 173, -1.1867, 19.8523, 0.13791, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 174, -1.1788, 19.907, 0.13808, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 175, -1.1708, 19.9607, 0.13825, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 176, -1.1629, 20.0133, 0.13841, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 177, -1.1549, 20.0648, 0.13858, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 178, -1.147, 20.1152, 0.13873, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 179, -1.139, 20.1644, 0.13889, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 180, -1.1311, 20.2125, 0.13904, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 181, -1.1232, 20.2595, 0.1392, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 182, -1.1153, 20.3053, 0.13934, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 183, -1.1074, 20.3499, 0.13949, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 184, -1.0996, 20.3934, 0.13963, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 185, -1.0917, 20.4357, 0.13977, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 186, -1.0838, 20.4769, 0.13991, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 187, -1.076, 20.517, 0.14005, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 188, -1.0681, 20.556, 0.14018, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 189, -1.0603, 20.5938, 0.14031, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 190, -1.0525, 20.6306, 0.14044, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 191, -1.0447, 20.6663, 0.14057, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 192, -1.0368, 20.7008, 0.1407, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 193, -1.029, 20.7344, 0.14082, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 194, -1.0212, 20.7668, 0.14094, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 195, -1.0134, 20.7982, 0.14106, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 196, -1.0055, 20.8286, 0.14118, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 197, -0.9977, 20.858, 0.1413, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 198, -0.9898, 20.8863, 0.14142, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 199, -0.9819, 20.9137, 0.14153, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 200, -0.974, 20.9401, 0.14164, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 201, -0.9661, 20.9656, 0.14176, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 202, -0.9582, 20.9901, 0.14187, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 203, -0.9503, 21.0138, 0.14198, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 204, -0.9423, 21.0367, 0.14208, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 205, -0.9344, 21.0587, 0.14219, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 206, -0.9264, 21.0801, 0.1423, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 207, -0.9184, 21.1007, 0.1424, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 208, -0.9104, 21.1206, 0.1425, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 209, -0.9024, 21.1399, 0.14261, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 210, -0.8944, 21.1586, 0.14271, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 211, -0.8863, 21.1768, 0.14281, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 212, -0.8783, 21.1944, 0.14291, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 213, -0.8703, 21.2116, 0.14301, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 214, -0.8623, 21.2282, 0.14311, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 215, -0.8542, 21.2444, 0.1432, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 216, -0.8462, 21.2603, 0.1433, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 217, -0.8382, 21.2757, 0.1434, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 218, -0.8301, 21.2908, 0.14349, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 219, -0.8221, 21.3055, 0.14359, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 220, -0.814, 21.32, 0.14368, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 221, -0.806, 21.3341, 0.14377, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 222, -0.798, 21.348, 0.14386, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 223, -0.7899, 21.3617, 0.14396, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 224, -0.7819, 21.3752, 0.14405, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 225, -0.7738, 21.3884, 0.14414, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 226, -0.7658, 21.4014, 0.14423, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 227, -0.7577, 21.4143, 0.14432, N'Referencia OMS 2007 (5–19 años)');
INSERT INTO dbo.DENGUE_REF_OMS_IMC_LMS (sexo, mes_edad, param_l, param_m, param_s, fuente_oms) VALUES (N'F', 228, -0.7496, 21.4269, 0.14441, N'Referencia OMS 2007 (5–19 años)');

INSERT INTO dbo.DENGUE_CORTE_CLASIFICACION_IMC (ambito, codigo, categoria, valor_min, valor_max, severidad, usa_peso_ideal, es_factor_riesgo_b1, orden) VALUES (N'ADULTO', N'bajo', N'Bajo peso', NULL, 18.5, 1, 0, 0, 1);
INSERT INTO dbo.DENGUE_CORTE_CLASIFICACION_IMC (ambito, codigo, categoria, valor_min, valor_max, severidad, usa_peso_ideal, es_factor_riesgo_b1, orden) VALUES (N'ADULTO', N'normal', N'Normal', 18.5, 24.99, 0, 0, 0, 2);
INSERT INTO dbo.DENGUE_CORTE_CLASIFICACION_IMC (ambito, codigo, categoria, valor_min, valor_max, severidad, usa_peso_ideal, es_factor_riesgo_b1, orden) VALUES (N'ADULTO', N'sobrepeso', N'Sobrepeso', 25.0, 29.99, 1, 1, 0, 3);
INSERT INTO dbo.DENGUE_CORTE_CLASIFICACION_IMC (ambito, codigo, categoria, valor_min, valor_max, severidad, usa_peso_ideal, es_factor_riesgo_b1, orden) VALUES (N'ADULTO', N'obesidad', N'Obesidad', 30.0, 39.99, 1, 1, 0, 4);
INSERT INTO dbo.DENGUE_CORTE_CLASIFICACION_IMC (ambito, codigo, categoria, valor_min, valor_max, severidad, usa_peso_ideal, es_factor_riesgo_b1, orden) VALUES (N'ADULTO', N'obesidad_morbida', N'Obesidad mórbida', 40.0, NULL, 2, 1, 1, 5);
INSERT INTO dbo.DENGUE_CORTE_CLASIFICACION_IMC (ambito, codigo, categoria, valor_min, valor_max, severidad, usa_peso_ideal, es_factor_riesgo_b1, orden) VALUES (N'MENOR_5', N'delgadez_severa', N'Delgadez severa', NULL, -3.01, 2, 0, 0, 1);
INSERT INTO dbo.DENGUE_CORTE_CLASIFICACION_IMC (ambito, codigo, categoria, valor_min, valor_max, severidad, usa_peso_ideal, es_factor_riesgo_b1, orden) VALUES (N'MENOR_5', N'delgadez', N'Delgadez', -3.0, -2.01, 1, 0, 0, 2);
INSERT INTO dbo.DENGUE_CORTE_CLASIFICACION_IMC (ambito, codigo, categoria, valor_min, valor_max, severidad, usa_peso_ideal, es_factor_riesgo_b1, orden) VALUES (N'MENOR_5', N'normal', N'Normal', -2.0, 1.0, 0, 0, 0, 3);
INSERT INTO dbo.DENGUE_CORTE_CLASIFICACION_IMC (ambito, codigo, categoria, valor_min, valor_max, severidad, usa_peso_ideal, es_factor_riesgo_b1, orden) VALUES (N'MENOR_5', N'riesgo_sobrepeso', N'Riesgo de sobrepeso', 1.01, 2.0, 1, 0, 0, 4);
INSERT INTO dbo.DENGUE_CORTE_CLASIFICACION_IMC (ambito, codigo, categoria, valor_min, valor_max, severidad, usa_peso_ideal, es_factor_riesgo_b1, orden) VALUES (N'MENOR_5', N'sobrepeso', N'Sobrepeso', 2.01, 3.0, 1, 1, 0, 5);
INSERT INTO dbo.DENGUE_CORTE_CLASIFICACION_IMC (ambito, codigo, categoria, valor_min, valor_max, severidad, usa_peso_ideal, es_factor_riesgo_b1, orden) VALUES (N'MENOR_5', N'obesidad', N'Obesidad', 3.01, NULL, 2, 1, 0, 6);
INSERT INTO dbo.DENGUE_CORTE_CLASIFICACION_IMC (ambito, codigo, categoria, valor_min, valor_max, severidad, usa_peso_ideal, es_factor_riesgo_b1, orden) VALUES (N'DE_5_A_19', N'delgadez_severa', N'Delgadez severa', NULL, -3.01, 2, 0, 0, 1);
INSERT INTO dbo.DENGUE_CORTE_CLASIFICACION_IMC (ambito, codigo, categoria, valor_min, valor_max, severidad, usa_peso_ideal, es_factor_riesgo_b1, orden) VALUES (N'DE_5_A_19', N'delgadez', N'Delgadez', -3.0, -2.01, 1, 0, 0, 2);
INSERT INTO dbo.DENGUE_CORTE_CLASIFICACION_IMC (ambito, codigo, categoria, valor_min, valor_max, severidad, usa_peso_ideal, es_factor_riesgo_b1, orden) VALUES (N'DE_5_A_19', N'normal', N'Normal', -2.0, 1.0, 0, 0, 0, 3);
INSERT INTO dbo.DENGUE_CORTE_CLASIFICACION_IMC (ambito, codigo, categoria, valor_min, valor_max, severidad, usa_peso_ideal, es_factor_riesgo_b1, orden) VALUES (N'DE_5_A_19', N'sobrepeso', N'Sobrepeso', 1.01, 2.0, 1, 1, 0, 4);
INSERT INTO dbo.DENGUE_CORTE_CLASIFICACION_IMC (ambito, codigo, categoria, valor_min, valor_max, severidad, usa_peso_ideal, es_factor_riesgo_b1, orden) VALUES (N'DE_5_A_19', N'obesidad', N'Obesidad', 2.01, NULL, 2, 1, 0, 5);

INSERT INTO dbo.DENGUE_POSOLOGIA_PARACETAMOL (codigo, poblacion, dosis_min_mg_o_mgkg, dosis_max_mg_o_mgkg, es_por_kg, intervalo_horas_texto, max_dosis_24h, tope_diario_valor, tope_diario_unidad, nota_clinica) VALUES (N'ADULTO', N'Adulto (>=18 años)', 500.0, 1000.0, 0, N'cada 6–8 horas', NULL, 4000.0, N'mg/día', N'Solo si hay fiebre. Máximo 4 g al día. Precaución en hepatopatía o enfermedad renal.');
INSERT INTO dbo.DENGUE_POSOLOGIA_PARACETAMOL (codigo, poblacion, dosis_min_mg_o_mgkg, dosis_max_mg_o_mgkg, es_por_kg, intervalo_horas_texto, max_dosis_24h, tope_diario_valor, tope_diario_unidad, nota_clinica) VALUES (N'NINO', N'Niño (<18 años)', 10.0, 15.0, 1, N'cada 6 horas', 5, 75.0, N'mg/kg/día', N'Solo si hay fiebre. Calcular con peso real; máximo 5 dosis en 24 h y 75 mg/kg/día.');

INSERT INTO dbo.DENGUE_PRESENTACION_PARACETAMOL (codigo, nombre, concentracion_mg_por_ml, mg_por_tableta, gotas_por_ml, mg_por_gota, peso_minimo_recomendado_kg, nota_uso, orden) VALUES (N'24', N'Jarabe 120 mg/5 mL', 24.0, NULL, NULL, NULL, NULL, N'Dividir dosis (mg) entre 24 para obtener mL por toma.', 1);
INSERT INTO dbo.DENGUE_PRESENTACION_PARACETAMOL (codigo, nombre, concentracion_mg_por_ml, mg_por_tableta, gotas_por_ml, mg_por_gota, peso_minimo_recomendado_kg, nota_uso, orden) VALUES (N'32', N'Jarabe 160 mg/5 mL', 32.0, NULL, NULL, NULL, NULL, N'Dividir dosis (mg) entre 32 para obtener mL por toma.', 2);
INSERT INTO dbo.DENGUE_PRESENTACION_PARACETAMOL (codigo, nombre, concentracion_mg_por_ml, mg_por_tableta, gotas_por_ml, mg_por_gota, peso_minimo_recomendado_kg, nota_uso, orden) VALUES (N'100', N'Gotas 100 mg/mL (1 mL = 20 gotas)', 100.0, NULL, 20, 5.0, NULL, N'Se asume 1 gota = 5 mg; verificar la equivalencia en el frasco.', 3);
INSERT INTO dbo.DENGUE_PRESENTACION_PARACETAMOL (codigo, nombre, concentracion_mg_por_ml, mg_por_tableta, gotas_por_ml, mg_por_gota, peso_minimo_recomendado_kg, nota_uso, orden) VALUES (N'500x', N'Tableta 500 mg', NULL, 500.0, NULL, NULL, 33.0, N'No permite ajustar bien la dosis por peso en niños <33 kg.', 4);

INSERT INTO dbo.DENGUE_MEDICAMENTO_CONTRAINDICADO (codigo, nombre, aplica_todos_grupos, solo_grupo_especifico_id, nivel_prohibicion, motivo, orden) VALUES (N'aas', N'Ácido acetilsalicílico (Aspirina / AAS)', 1, NULL, N'PROHIBIDO_ABSOLUTO', N'Riesgo de sangrado y síndrome de Reye; prohibido por cualquier vía.', 1);
INSERT INTO dbo.DENGUE_MEDICAMENTO_CONTRAINDICADO (codigo, nombre, aplica_todos_grupos, solo_grupo_especifico_id, nivel_prohibicion, motivo, orden) VALUES (N'aine', N'AINEs (diclofenaco, naproxeno, ibuprofeno y otros)', 1, NULL, N'PROHIBIDO_ABSOLUTO', N'Riesgo de hemorragia digestiva y daño renal; prohibido por cualquier vía.', 2);
INSERT INTO dbo.DENGUE_MEDICAMENTO_CONTRAINDICADO (codigo, nombre, aplica_todos_grupos, solo_grupo_especifico_id, nivel_prohibicion, motivo, orden) VALUES (N'corticoide', N'Corticoides', 1, NULL, N'PROHIBIDO_ABSOLUTO', N'Contraindicados en manejo habitual de dengue por ninguna vía.', 3);
INSERT INTO dbo.DENGUE_MEDICAMENTO_CONTRAINDICADO (codigo, nombre, aplica_todos_grupos, solo_grupo_especifico_id, nivel_prohibicion, motivo, orden) VALUES (N'metamizol_ev', N'Metamizol parenteral', 1, NULL, N'PROHIBIDO_ABSOLUTO', N'Riesgo de hipotensión grave; prohibido por vía parenteral.', 4);
INSERT INTO dbo.DENGUE_MEDICAMENTO_CONTRAINDICADO (codigo, nombre, aplica_todos_grupos, solo_grupo_especifico_id, nivel_prohibicion, motivo, orden) VALUES (N'antiemetico_b2', N'Antieméticos', 0, N'B2', N'EVITAR_EN_GRUPO', N'Evitar en Grupo B2 según flujograma y NTS 211.', 5);
INSERT INTO dbo.DENGUE_MEDICAMENTO_CONTRAINDICADO (codigo, nombre, aplica_todos_grupos, solo_grupo_especifico_id, nivel_prohibicion, motivo, orden) VALUES (N'antialgico_b2', N'Antiálgicos', 0, N'B2', N'EVITAR_EN_GRUPO', N'Evitar en Grupo B2 según flujograma y NTS 211.', 6);
INSERT INTO dbo.DENGUE_MEDICAMENTO_CONTRAINDICADO (codigo, nombre, aplica_todos_grupos, solo_grupo_especifico_id, nivel_prohibicion, motivo, orden) VALUES (N'diuretico_b2', N'Diuréticos', 0, N'B2', N'EVITAR_EN_GRUPO', N'Evitar en Grupo B2; interfieren con valoración de volemia y diuresis.', 7);

INSERT INTO dbo.DENGUE_INDICACION_CLINICA (codigo, categoria, grupo_aplica_id, texto, orden, activo) VALUES (N'FIEBRE_MEDIOS_FISICOS_01', N'FIEBRE_MEDIOS_FISICOS', NULL, N'Antes de dar paracetamol, usar medios físicos: baño tibio de 10 a 15 minutos (agua 2 °C por debajo de la temperatura del paciente).', 1, 1);
INSERT INTO dbo.DENGUE_INDICACION_CLINICA (codigo, categoria, grupo_aplica_id, texto, orden, activo) VALUES (N'ALARMA_EDU_01', N'ALARMA_EDUCACION', NULL, N'Dolor abdominal intenso y continuo', 1, 1);
INSERT INTO dbo.DENGUE_INDICACION_CLINICA (codigo, categoria, grupo_aplica_id, texto, orden, activo) VALUES (N'ALARMA_EDU_02', N'ALARMA_EDUCACION', NULL, N'Vómitos persistentes', 2, 1);
INSERT INTO dbo.DENGUE_INDICACION_CLINICA (codigo, categoria, grupo_aplica_id, texto, orden, activo) VALUES (N'ALARMA_EDU_03', N'ALARMA_EDUCACION', NULL, N'Sangrado por encías, nariz o piel', 3, 1);
INSERT INTO dbo.DENGUE_INDICACION_CLINICA (codigo, categoria, grupo_aplica_id, texto, orden, activo) VALUES (N'ALARMA_EDU_04', N'ALARMA_EDUCACION', NULL, N'Somnolencia, irritabilidad o decaimiento', 4, 1);
INSERT INTO dbo.DENGUE_INDICACION_CLINICA (codigo, categoria, grupo_aplica_id, texto, orden, activo) VALUES (N'ALARMA_EDU_05', N'ALARMA_EDUCACION', NULL, N'Orina poco o nada (menos de 1 vez cada 6 h)', 5, 1);
INSERT INTO dbo.DENGUE_INDICACION_CLINICA (codigo, categoria, grupo_aplica_id, texto, orden, activo) VALUES (N'ALARMA_EDU_06', N'ALARMA_EDUCACION', NULL, N'Frialdad de manos y pies, mareo o desmayo', 6, 1);
INSERT INTO dbo.DENGUE_INDICACION_CLINICA (codigo, categoria, grupo_aplica_id, texto, orden, activo) VALUES (N'SEG_A_01', N'SEGUIMIENTO', N'A', N'Reposo en casa, uso de mosquitero y entrega de carnet de seguimiento.', 1, 1);
INSERT INTO dbo.DENGUE_INDICACION_CLINICA (codigo, categoria, grupo_aplica_id, texto, orden, activo) VALUES (N'SEG_A_02', N'SEGUIMIENTO', N'A', N'Control cada 24 h hasta 24–48 h después de caer la fiebre; si aparece un signo de alarma acudir de inmediato (se maneja como B2).', 2, 1);
INSERT INTO dbo.DENGUE_INDICACION_CLINICA (codigo, categoria, grupo_aplica_id, texto, orden, activo) VALUES (N'SEG_B1_01', N'SEGUIMIENTO', N'B1', N'Monitoreo cada hora y vigilancia de signos de alarma al caer la fiebre; seguimiento 24–48 h después.', 3, 1);
INSERT INTO dbo.DENGUE_INDICACION_CLINICA (codigo, categoria, grupo_aplica_id, texto, orden, activo) VALUES (N'ALTA_01', N'CRITERIO_ALTA', NULL, N'Afebril más de 48 horas sin antipirético.', 1, 1);
INSERT INTO dbo.DENGUE_INDICACION_CLINICA (codigo, categoria, grupo_aplica_id, texto, orden, activo) VALUES (N'ALTA_02', N'CRITERIO_ALTA', NULL, N'Buen estado general, hemodinamia estable, diuresis adecuada y sin dificultad respiratoria.', 2, 1);
INSERT INTO dbo.DENGUE_INDICACION_CLINICA (codigo, categoria, grupo_aplica_id, texto, orden, activo) VALUES (N'ALTA_03', N'CRITERIO_ALTA', NULL, N'Luego de 7 días de enfermedad desde el inicio de fiebre.', 3, 1);
INSERT INTO dbo.DENGUE_INDICACION_CLINICA (codigo, categoria, grupo_aplica_id, texto, orden, activo) VALUES (N'GRAL_01', N'REGLA_GENERAL', NULL, N'Notificar y llenar la ficha clínico-epidemiológica.', 1, 1);
INSERT INTO dbo.DENGUE_INDICACION_CLINICA (codigo, categoria, grupo_aplica_id, texto, orden, activo) VALUES (N'GRAL_02', N'REGLA_GENERAL', NULL, N'Reclasificar en cada control: el paciente puede cambiar de grupo.', 2, 1);
INSERT INTO dbo.DENGUE_INDICACION_CLINICA (codigo, categoria, grupo_aplica_id, texto, orden, activo) VALUES (N'GRAL_03', N'REGLA_GENERAL', NULL, N'El hematocrito o las plaquetas no deben retrasar la hidratación.', 3, 1);
INSERT INTO dbo.DENGUE_INDICACION_CLINICA (codigo, categoria, grupo_aplica_id, texto, orden, activo) VALUES (N'GRAL_04', N'REGLA_GENERAL', NULL, N'Presión elevada (>=140/90 en adultos): valorar HTA y marcarla como comorbilidad.', 4, 1);
INSERT INTO dbo.DENGUE_INDICACION_CLINICA (codigo, categoria, grupo_aplica_id, texto, orden, activo) VALUES (N'GRAL_05', N'REGLA_GENERAL', NULL, N'Gestante: manejo conjunto con Ginecología y vigilancia fetal.', 5, 1);
INSERT INTO dbo.DENGUE_INDICACION_CLINICA (codigo, categoria, grupo_aplica_id, texto, orden, activo) VALUES (N'GRAL_06', N'REGLA_GENERAL', NULL, N'Menor de 1 año o mayor de 65 años: hidratar con cuidado y monitoreo estrecho.', 6, 1);

-- -----------------------------------------------------------------------------
-- 4. CUENTA ADMINISTRADOR INICIAL Y UNIÓN T-SQL CON HISMINSA
-- -----------------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.DENGUE_CUENTA_USUARIO WHERE username = N'admin')
BEGIN
    INSERT INTO dbo.DENGUE_CUENTA_USUARIO (username, tipo_usuario_login, rol, password, salt, password_hash_sha256, must_change_password, activo, creado_por)
    VALUES (N'admin', N'SISTEMA', N'admin', N'pbkdf2_sha256$pending_seed', N'a7c91e04b2d85f36', N'e1b7e5c5fe1d25dda65e49ab04715a42e0d0a877813667e20a02a054f2f2b191', 0, 1, N'sistema');
END;

COMMIT TRANSACTION;
GO

-- =============================================================================
-- SCRIPT T-SQL DE UNIÓN HISMINSA PARA POBLAR CREDENCIALES INICIALES
-- Descomente la opción deseada (o ejecute `python manage.py seed_dengue` para
-- generar directamente el hash PBKDF2 de Django).
-- =============================================================================

-- OPCIÓN 1 (RECOMENDADA): username = Numero_Documento (DNI), clave inicial = Codigo_Unico
/*
INSERT INTO dbo.DENGUE_CUENTA_USUARIO (
    username, tipo_usuario_login, Id_Personal, Codigo_Unico, rol,
    password, salt, password_hash_sha256, must_change_password, activo, creado_por
)
SELECT
    LTRIM(RTRIM(p.Numero_Documento)) AS username,
    N'DNI' AS tipo_usuario_login,
    p.Id_Personal,
    e.Codigo_Unico,
    N'usuario' AS rol,
    LTRIM(RTRIM(e.Codigo_Unico)) AS password, -- auth_service.py / seed_dengue lo actualiza a PBKDF2
    N'' AS salt,
    LOWER(CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', CONCAT(':', LTRIM(RTRIM(e.Codigo_Unico)))), 2)) AS password_hash_sha256,
    1 AS must_change_password,
    1 AS activo,
    N'hisminsa_sync' AS creado_por
FROM dbo.MAESTRO_PERSONAL p
INNER JOIN dbo.MAESTRO_ESTABLECIMIENTO e
    ON p.Codigo_Unico = e.Codigo_Unico
WHERE p.Activo = 1
  AND e.Activo = 1
  AND LTRIM(RTRIM(ISNULL(p.Numero_Documento, N''))) <> N''
  AND NOT EXISTS (
      SELECT 1 FROM dbo.DENGUE_CUENTA_USUARIO c
      WHERE c.username = LTRIM(RTRIM(p.Numero_Documento))
  );
GO
*/

-- OPCIÓN 2 (INSTITUCIÓN): username = Codigo_Unico, clave inicial = Codigo_Unico
/*
INSERT INTO dbo.DENGUE_CUENTA_USUARIO (
    username, tipo_usuario_login, Id_Personal, Codigo_Unico, rol,
    password, must_change_password, activo, creado_por
)
SELECT
    LTRIM(RTRIM(e.Codigo_Unico)) AS username,
    N'CODIGO_UNICO' AS tipo_usuario_login,
    NULL AS Id_Personal,
    e.Codigo_Unico,
    N'usuario' AS rol,
    LTRIM(RTRIM(e.Codigo_Unico)) AS password,
    1 AS must_change_password,
    1 AS activo,
    N'hisminsa_sync' AS creado_por
FROM dbo.MAESTRO_ESTABLECIMIENTO e
WHERE e.Activo = 1
  AND NOT EXISTS (
      SELECT 1 FROM dbo.DENGUE_CUENTA_USUARIO c
      WHERE c.username = LTRIM(RTRIM(e.Codigo_Unico))
  );
GO
*/
