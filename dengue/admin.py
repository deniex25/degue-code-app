"""Registro de entidades en Django Admin con acciones para sincronizar y resetear credenciales HISMINSA."""

from django.contrib import admin, messages

from .models import (
    CategoriaPoblacion,
    Comorbilidad,
    CorteClasificacionImc,
    CriterioClasificacion,
    CuentaUsuario,
    CurvaReferenciaCurso,
    EsquemaHidratacion,
    FaseEnfermedad,
    GrupoClasificacion,
    IndicacionClinicaFija,
    MaestroEstablecimiento,
    MaestroPersonal,
    MedicamentoContraindicado,
    PasoEsquemaHidratacion,
    PresentacionParacetamol,
    ReferenciaOmsImcLms,
    ReferenciaPresionAnexo12,
    ReferenciaPresionTabla20,
    ReglaPosologiaParacetamol,
    VademecumMedicamento,
)


@admin.register(MaestroEstablecimiento)
class MaestroEstablecimientoAdmin(admin.ModelAdmin):
    list_display = ("id_establecimiento", "codigo_unico", "nombre_establecimiento", "categoria_establecimiento", "red", "microred")
    search_fields = ("codigo_unico", "nombre_establecimiento", "ubigueo_establecimiento")
    list_filter = ("categoria_establecimiento", "disa")


@admin.register(MaestroPersonal)
class MaestroPersonalAdmin(admin.ModelAdmin):
    list_display = ("id_personal", "numero_documento", "apellido_paterno_personal", "apellido_materno_personal", "nombres_personal", "numero_colegiatura", "establecimiento", "fecha_alta", "fecha_baja")
    search_fields = ("numero_documento", "apellido_paterno_personal", "nombres_personal", "numero_colegiatura", "establecimiento__codigo_unico")
    list_filter = ("id_profesion",)
    raw_id_fields = ("establecimiento",)


@admin.register(CuentaUsuario)
class CuentaUsuarioAdmin(admin.ModelAdmin):
    list_display = ("username", "tipo_usuario_login", "rol", "establecimiento", "must_change_password", "activo", "ultimo_acceso")
    search_fields = ("username", "personal__numero_documento", "establecimiento__codigo_unico")
    list_filter = ("rol", "tipo_usuario_login", "must_change_password", "activo")
    raw_id_fields = ("personal", "establecimiento")
    actions = ["resetear_clave_a_codigo_unico", "sincronizar_cuentas_hisminsa"]

    @admin.action(description="Restablecer clave inicial al Codigo_Unico del establecimiento")
    def resetear_clave_a_codigo_unico(self, request, queryset):
        ok = 0
        for cuenta in queryset.select_related("establecimiento", "personal"):
            if cuenta.establecimiento and cuenta.establecimiento.codigo_unico:
                cuenta.set_initial_password_from_establecimiento()
                cuenta.save(update_fields=["password", "salt", "password_hash_sha256", "must_change_password"])
                ok += 1
        self.message_user(request, f"Se restablecieron {ok} cuenta(s) con su Codigo_Unico como clave inicial.", messages.SUCCESS)

    @admin.action(description="Sincronizar cuentas faltantes desde MAESTRO_PERSONAL + MAESTRO_ESTABLECIMIENTO (DNI)")
    def sincronizar_cuentas_hisminsa(self, request, queryset):
        import seed_dengue_nts211
        from dengue import models as dengue_models

        res = seed_dengue_nts211.sincronizar_credenciales_hisminsa(dengue_models, estrategia_usuario="DNI")
        self.message_user(request, f"Sincronización HISMINSA completada: {res}", messages.INFO)


class PasoEsquemaInline(admin.TabularInline):
    model = PasoEsquemaHidratacion
    extra = 0


@admin.register(EsquemaHidratacion)
class EsquemaHidratacionAdmin(admin.ModelAdmin):
    list_display = ("codigo", "grupo", "poblacion", "via", "tope_volumen_24h_ml", "max_repeticiones_carga")
    list_filter = ("grupo", "poblacion", "via")
    inlines = [PasoEsquemaInline]


admin.site.register(FaseEnfermedad)
admin.site.register(CurvaReferenciaCurso)
admin.site.register(GrupoClasificacion)
admin.site.register(CriterioClasificacion)
admin.site.register(Comorbilidad)
admin.site.register(CategoriaPoblacion)
admin.site.register(PasoEsquemaHidratacion)
admin.site.register(ReferenciaPresionAnexo12)
admin.site.register(ReferenciaPresionTabla20)
admin.site.register(ReferenciaOmsImcLms)
admin.site.register(CorteClasificacionImc)
admin.site.register(ReglaPosologiaParacetamol)
admin.site.register(PresentacionParacetamol)
admin.site.register(MedicamentoContraindicado)
admin.site.register(IndicacionClinicaFija)


@admin.register(VademecumMedicamento)
class VademecumMedicamentoAdmin(admin.ModelAdmin):
    list_display = ("nombre", "principio_activo", "tipo_uso", "via", "origen", "grupo", "poblacion", "fase", "activo", "orden")
    list_filter = ("tipo_uso", "origen", "via", "activo", "grupo", "poblacion")
    search_fields = ("nombre", "principio_activo", "indicacion")
    list_editable = ("activo", "orden")
    readonly_fields = ("origen", "creado_en", "modificado_en", "modificado_por")

    def get_readonly_fields(self, request, obj=None):
        # Los registros NTS solo permiten editar 'activo'
        if obj and obj.origen == VademecumMedicamento.Origen.NTS:
            todos = [f.name for f in obj._meta.fields]
            return [f for f in todos if f != "activo"]
        return self.readonly_fields
