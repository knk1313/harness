from app.db import members, sessions
from app.web import Forbidden, Unauthorized


def current_user(request):
    user = sessions.user_for(request.cookies.get("sid"))
    if user is None:
        raise Unauthorized()
    return user


def require_role(user, project_id, role):
    if members.role_of(user.id, project_id) != role:
        raise Forbidden()
