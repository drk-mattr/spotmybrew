package com.spotmybrew.app.data

/** Cambios locales (optimistas) sobre listas de personas. */
object People {
    /** Marca seguir/dejar de seguir y ajusta su contador de seguidores (sin bajar de 0). */
    fun withFollowing(u: User, follow: Boolean): User {
        if ((u.following == true) == follow) return u
        return u.copy(following = follow, followersCount = (u.followersCount + if (follow) 1 else -1).coerceAtLeast(0))
    }

    /** Agrega una página sin repetir a nadie que ya esté en la lista. */
    fun dedupe(current: List<User>, page: List<User>): List<User> {
        val seen = current.mapTo(HashSet()) { it.id }
        return page.filter { seen.add(it.id) }
    }
}
