"""Rutas HTTP y API JSON de la app Dengue NTS 211."""

from django.urls import path

from . import views

app_name = "dengue"

urlpatterns = [
    path("", views.index_view, name="index"),
    path("api/health/", views.health_view, name="health"),
    path("api/auth/login/", views.auth_login_view, name="auth_login"),
    path("api/auth/logout/", views.auth_logout_view, name="auth_logout"),
    path("api/auth/session/", views.auth_session_view, name="auth_session"),
    path("api/auth/change-password/", views.auth_change_password_view, name="auth_change_password"),
    path("api/auth/personal/<str:dni>/", views.auth_personal_dni_view, name="auth_personal_dni"),
    path("api/auth/accounts/", views.auth_accounts_list_view, name="auth_accounts_list"),
    path("api/auth/accounts/create/", views.auth_accounts_create_view, name="auth_accounts_create"),
    path("api/auth/accounts/sync-hisminsa/", views.auth_accounts_sync_hisminsa_view, name="auth_accounts_sync"),
    path("api/auth/accounts/<str:username>/reset/", views.auth_accounts_reset_view, name="auth_accounts_reset"),
    path("api/auth/accounts/<str:username>/toggle/", views.auth_accounts_toggle_view, name="auth_accounts_toggle"),
    path("api/catalogos/", views.catalogos_view, name="catalogos"),
    path("api/evaluar/datos/", views.evaluar_datos_view, name="evaluar_datos"),
    path("api/evaluar/clasificacion/", views.evaluar_clasificacion_view, name="evaluar_clasificacion"),
    path("api/evaluar/plan/", views.evaluar_plan_view, name="evaluar_plan"),
    path("api/evaluar/flujo-urinario/", views.evaluar_flujo_urinario_view, name="evaluar_flujo_urinario"),
    path("api/evaluar/completo/", views.evaluar_completo_view, name="evaluar_completo"),
    # Vademécum del Dengue
    path("api/vademecum/", views.vademecum_list_view, name="vademecum_list"),
    path("api/vademecum/crear/", views.vademecum_create_view, name="vademecum_create"),
    path("api/vademecum/<int:med_id>/", views.vademecum_detail_view, name="vademecum_detail"),
    path("api/vademecum/<int:med_id>/editar/", views.vademecum_update_view, name="vademecum_update"),
    path("api/vademecum/<int:med_id>/eliminar/", views.vademecum_delete_view, name="vademecum_delete"),
]
