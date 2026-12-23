import { html, type Safe } from "./html";

export type Comment = { author: string; body: string };

export function commentView(comment: Comment): Safe {
  return html`<li title="${comment.author}"><b>${comment.author}</b><p>${comment.body}</p></li>`;
}

export function commentList(comments: Comment[]): Safe {
  if (comments.length === 0) return html`<p>No comments yet</p>`;
  return html`<ul>${comments.map(commentView)}</ul>`;
}
