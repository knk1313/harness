from app.auth import current_user, require_role
from app.db import projects
from app.web import route


@route("POST", "/projects/<project_id>/archive")
def archive(request, project_id):
    require_role(current_user(request), project_id, "admin")
    projects.update(project_id, archived=True)
    return {"ok": True}


@route("DELETE", "/projects/<project_id>")
def delete(request, project_id):
    require_role(current_user(request), project_id, "admin")
    projects.delete(project_id)
    return {"ok": True}


@route("POST", "/projects/<project_id>/restore")
def restore(request, project_id):
    user = current_user(request)
    projects.update(project_id, archived=False, restored_by=user.id)
    return {"ok": True}
