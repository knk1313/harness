import { html, type Safe } from "./html";

export type Comment = { author: string; body: string };

export function commentView(comment: Comment): Safe {
  return html`<p>${comment.body}</p>`;
}
