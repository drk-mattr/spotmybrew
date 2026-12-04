package com.spotmybrew.app

import com.spotmybrew.app.data.Push
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** Pantalla previa al permiso de notificaciones (también para quien ya tenía sesión desde 1.2). */
class PushOfferTest {
    private fun offer(
        available: Boolean = true,
        shown: Boolean = false,
        needs: Boolean = true,
        granted: Boolean = false,
        deniedForever: Boolean = false,
    ) = Push.shouldOfferPermission(available, shown, needs, granted, deniedForever)

    @Test fun offeredOnceWhenEverythingLinesUp() {
        assertTrue(offer())
        assertFalse("ya se mostró", offer(shown = true))
    }

    @Test fun notWithoutFirebase() = assertFalse(offer(available = false))

    @Test fun notBeforeAndroid13() = assertFalse(offer(needs = false))

    @Test fun notWhenGranted() = assertFalse(offer(granted = true))

    @Test fun notWhenDeniedForever() = assertFalse(offer(deniedForever = true))

    @Test fun deniedForeverHeuristic() {
        // Nunca se pidió (p. ej. venía de 1.2): no está negado para siempre.
        assertFalse(Push.deniedPermanently(requestedBefore = false, granted = false, showRationale = false))
        // Se pidió, lo negó una vez: Android todavía muestra el diálogo.
        assertFalse(Push.deniedPermanently(requestedBefore = true, granted = false, showRationale = true))
        // Se pidió y ya no toca explicar: negado para siempre.
        assertTrue(Push.deniedPermanently(requestedBefore = true, granted = false, showRationale = false))
        assertFalse(Push.deniedPermanently(requestedBefore = true, granted = true, showRationale = false))
    }
}
