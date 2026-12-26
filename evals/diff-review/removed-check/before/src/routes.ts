import { router } from "./router";
import { requireUser } from "./session";
import { renameDocument, showDocument } from "./documents";

router.get("/documents/:id", async (req) => showDocument(await requireUser(req), req.params.id));
router.patch("/documents/:id", async (req) => renameDocument(await requireUser(req), req.params.id, req.body.title));
