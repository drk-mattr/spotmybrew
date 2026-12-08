package com.spotmybrew.app

import android.app.Activity
import android.content.Intent
import okhttp3.Interceptor

/** En release no hay modo de ejemplo: todo esto no hace nada (la versión de debug está en src/debug). */
object DebugHooks {
    val mock: Boolean get() = false

    fun interceptor(): Interceptor? = null

    fun configure(activity: Activity, intent: Intent?, session: Session) = Unit
}
