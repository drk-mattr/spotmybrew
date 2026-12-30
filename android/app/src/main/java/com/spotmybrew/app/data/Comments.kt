package com.spotmybrew.app.data

/** Reportar un comentario (POST /v1/reports con `target_type: "comment"`). */
class CommentTarget(id: Int) : ReportTarget("comment", id)

/** Páginas de comentarios: cada página llega más viejo primero; las anteriores se agregan arriba. */
object Comments {
    /** Une la página anterior (más vieja) arriba de lo que ya hay, sin repetir. */
    fun prependOlder(current: List<Comment>, older: List<Comment>): List<Comment> {
        val ids = current.mapTo(HashSet()) { it.id }
        return older.filter { ids.add(it.id) } + current
    }

    /** Agrega el que acabo de publicar al final (el más nuevo). */
    fun appendNew(current: List<Comment>, comment: Comment): List<Comment> =
        if (current.any { it.id == comment.id }) current else current + comment

    /** Se puede escribir: hay sesión y el autor los acepta (null = no sabemos; el API decide). */
    fun canWrite(signedIn: Boolean, enabled: Boolean?): Boolean = signedIn && enabled != false

    /** Cambia un comentario ya editado en su lugar. */
    fun replace(current: List<Comment>, comment: Comment): List<Comment> = current.map { if (it.id == comment.id) comment else it }

    /** Se puede publicar: texto con algo y dentro del máximo. */
    fun canSend(text: String): Boolean = text.isNotBlank() && text.trim().length <= COMMENT_MAX
}
