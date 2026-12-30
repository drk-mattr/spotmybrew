package com.spotmybrew.app.ui

import androidx.annotation.StringRes
import com.spotmybrew.app.R
import androidx.compose.ui.res.stringResource
import android.net.Uri
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.navigation.NavGraph.Companion.findStartDestination
import androidx.navigation.NavHostController
import androidx.navigation.NavType
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.currentBackStackEntryAsState
import androidx.navigation.compose.rememberNavController
import androidx.navigation.navArgument
import com.spotmybrew.app.Session
import com.spotmybrew.app.SessionRoute
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.TextButton
import com.spotmybrew.app.ui.screens.ErrorText
import kotlinx.coroutines.launch
import com.spotmybrew.app.data.Kind
import com.spotmybrew.app.data.RateTarget
import com.spotmybrew.app.ui.components.AppIcons
import com.spotmybrew.app.ui.components.LocalPhotoViewer
import com.spotmybrew.app.ui.components.PhotoItem
import com.spotmybrew.app.ui.components.PhotoViewer
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.remember
import com.spotmybrew.app.ui.screens.AddPlaceScreen
import com.spotmybrew.app.ui.screens.AdminScreen
import com.spotmybrew.app.ui.screens.AdminSectionScreen
import com.spotmybrew.app.ui.screens.CafeScreen
import com.spotmybrew.app.ui.screens.DoneScreen
import com.spotmybrew.app.ui.screens.ExploreScreen
import com.spotmybrew.app.ui.screens.FeedScreen
import com.spotmybrew.app.ui.screens.LoginScreen
import com.spotmybrew.app.ui.screens.LockScreen
import com.spotmybrew.app.ui.components.ConfirmDialog
import androidx.compose.ui.platform.LocalContext
import android.widget.Toast
import com.spotmybrew.app.ui.screens.MapScreen
import com.spotmybrew.app.ui.screens.NotificationsScreen
import com.spotmybrew.app.ui.screens.FollowsScreen
import com.spotmybrew.app.ui.screens.PeopleSearchScreen
import com.spotmybrew.app.ui.screens.LikesScreen
import com.spotmybrew.app.ui.components.LikeButton
import androidx.compose.ui.platform.LocalLifecycleOwner
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.repeatOnLifecycle
import com.spotmybrew.app.data.Notifications
import kotlinx.coroutines.delay
import com.spotmybrew.app.ui.screens.ProfileScreen
import com.spotmybrew.app.ui.screens.RateScreen
import com.spotmybrew.app.ui.screens.SearchScreen
import com.spotmybrew.app.ui.screens.UsernameScreen
import com.spotmybrew.app.ui.screens.WhereScreen
import com.spotmybrew.app.ui.screens.SettingsScreen
import com.spotmybrew.app.ui.screens.LanguageScreen
import com.spotmybrew.app.ui.screens.PushPromptScreen
import com.spotmybrew.app.ui.components.CommentsSheet
import com.spotmybrew.app.ui.components.CommentsTarget
import com.spotmybrew.app.ui.components.LocalComments
import com.spotmybrew.app.data.PushTarget
import com.spotmybrew.app.data.resolve
import com.spotmybrew.app.data.CheckinDetail
import com.spotmybrew.app.ui.screens.CheckinScreen
import com.spotmybrew.app.data.ChatFolder
import com.spotmybrew.app.ui.screens.ChatInfoScreen
import com.spotmybrew.app.ui.screens.ChatScreen
import com.spotmybrew.app.ui.screens.InboxScreen
import com.spotmybrew.app.ui.screens.NewConversationScreen
import android.Manifest
import android.os.Build
import androidx.core.app.ActivityCompat

private data class TabItem(val route: String, @StringRes val label: Int, val icon: ImageVector)

private val leftTabs = listOf(TabItem("inicio", R.string.root_tab_home, AppIcons.Home), TabItem("explorar", R.string.root_tab_explore, AppIcons.Explore))
private val rightTabs = listOf(TabItem("mapa", R.string.root_tab_map, AppIcons.Map), TabItem("perfil", R.string.root_tab_profile, AppIcons.Person))
private val tabRoutes = setOf("inicio", "explorar", "mapa", "perfil")

/** Rutas del flujo de calificar: pantalla completa, sin barra. */
private fun hidesNav(route: String?) =
    route == null || route == "calificar" || route == "buscar" || route == "agregar" || route.startsWith("rate") || route.startsWith("done") ||
        route.startsWith("checkin/") ||
        route == "chat/{id}"

/** Navegación entre pantallas, con helpers para no repetir rutas. */
class Nav(val controller: NavHostController, private val onComments: (CommentsTarget) -> Unit = {}) {
    fun cafe(id: Int) = controller.navigate("cafe/$id")
    fun settings() = controller.navigate("ajustes") { launchSingleTop = true }
    fun comments(target: CommentsTarget) = onComments(target)

    /** Abre lo que señala un push o un aviso (check-in → su pantalla, bajando a comentarios si es uno; persona; lugar). */
    fun open(target: PushTarget) {
        when (target) {
            is PushTarget.User -> user(target.username)
            is PushTarget.Cafe -> cafe(target.id)
            is PushTarget.Checkin -> checkin(target.id, comments = target.openComments, cafeId = target.cafeId)
            is PushTarget.Conversation -> { inbox(); chat(target.id) }
            is PushTarget.Rate -> rate(RateTarget(target.name, null, target.cafeId, null, target.kind))
            PushTarget.FollowRequests -> { notifications(); followRequests() }
        }
    }

    // Contrato v8 y v10: sugerencias, solicitudes y cuentas bloqueadas.
    fun suggestions() = controller.navigate("sugerencias") { launchSingleTop = true }
    fun followRequests() = controller.navigate("solicitudes") { launchSingleTop = true }
    fun blockedAccounts() = controller.navigate("bloqueadas") { launchSingleTop = true }

    // Contrato v7 §3: Archivo de stories (Perfil › Archivo).
    fun storyArchive() = controller.navigate("stories/archivo") { launchSingleTop = true }

    // Contrato v7: chat.
    fun inbox() = controller.navigate("mensajes") { launchSingleTop = true }
    fun newConversation() = controller.navigate("mensajes/nuevo")
    fun chat(id: Int) = controller.navigate("chat/$id")
    fun chatInfo(id: Int) = controller.navigate("chat/$id/info")
    /** "Nuevo mensaje" → el chat (sin dejar "Nuevo mensaje" atrás). */
    fun replaceWithChat(id: Int) = controller.navigate("chat/$id") { popUpTo("mensajes/nuevo") { inclusive = true } }
    /** Sale del chat y de su info (regresa a la bandeja). */
    fun popChat(id: Int) {
        if (!controller.popBackStack("chat/{id}", inclusive = true)) back()
    }
    /** Solo modo de ejemplo: abre una ruta tal cual. */
    fun route(route: String) = controller.navigate(route)

    /** Una calificación sola (tarjeta + comentarios). */
    fun checkin(id: Int, comments: Boolean = false, cafeId: Int? = null) =
        controller.navigate(CheckinDetail.route(id, comments, cafeId))

    /** Al terminar de calificar: abre la cafetería y saca el flujo de calificar del back stack. */
    fun cafeAfterRating(id: Int) = controller.navigate("cafe/$id") { popUpTo("inicio") }
    fun search() = controller.navigate("buscar")
    fun user(username: String) = controller.navigate("user/${Uri.encode(username)}")
    /** Abre Estrellas; con `replacing` saca esa ruta del back stack (p. ej. el alta del lugar). */
    fun rate(target: RateTarget, replacing: String? = null) = controller.navigate(
        "rate?name=${Uri.encode(target.name)}&address=${Uri.encode(target.address ?: "")}" +
            "&cafeId=${target.cafeId ?: -1}&placeId=${Uri.encode(target.placeId ?: "")}&kind=${target.kind.api}"
    ) { if (replacing != null) popUpTo(replacing) { inclusive = true } }
    fun addPlace() = controller.navigate("agregar")
    /** Panel de admin; con `section` abre esa sección (reportes, reclamos, usuarios, lugares). */
    fun admin(section: String? = null) = controller.navigate(if (section == null) "admin" else "admin/$section")
    fun people() = controller.navigate("personas")
    fun follows(username: String, followers: Boolean) = controller.navigate("follows/${Uri.encode(username)}?followers=$followers")
    fun likes(checkinId: Int) = controller.navigate("likes/$checkinId")
    fun notifications() = controller.navigate("avisos") { launchSingleTop = true }
    fun done(cafeId: Int, count: Int, rating: Double) = controller.navigate("done/$cafeId/$count?rating=$rating")
    fun tab(route: String) = controller.navigate(route) {
        popUpTo(controller.graph.findStartDestination().id) { saveState = true }
        launchSingleTop = true
        restoreState = true
    }

    /** Contrato v10: volver a la raíz de la pestaña (descarta lo empujado). */
    fun popToTab(route: String) {
        if (!controller.popBackStack(route, inclusive = false)) {
            controller.navigate(route) {
                popUpTo(controller.graph.findStartDestination().id) { saveState = false }
                launchSingleTop = true
            }
        }
    }
    fun home() = controller.navigate("inicio") { popUpTo(0) }
    fun back() {
        if (!controller.popBackStack()) home()
    }
}

@Composable
fun SpotMyBrewRoot(session: Session) {
    SpotMyBrewTheme {
        // Al abrir y al desbloquear con huella o rostro: GET /v1/me con el token ya en memoria.
        LaunchedEffect(session.signedIn, session.locked) { session.refresh() }
        when (session.route) {
            // Primer arranque: el idioma se elige antes del correo.
            SessionRoute.Login -> if (session.needsLanguage) LanguageScreen(session) else LoginScreen(session)
            SessionRoute.Lock -> LockScreen(session)
            SessionRoute.Loading -> ProfileLoading(session)
            SessionRoute.Username -> UsernameScreen(session)
            SessionRoute.Main -> MainNav(session)
        }
    }
}

/** Desbloqueada pero sin saber quién es todavía: esperamos /v1/me (o reintentamos) antes de entrar. */
@Composable
private fun ProfileLoading(session: Session) {
    val scope = androidx.compose.runtime.rememberCoroutineScope()
    Box(Modifier.fillMaxSize().background(Brand.Bg).windowInsetsPadding(WindowInsets.safeDrawing).padding(28.dp)) {
        val error = session.profileError
        if (error == null) {
            val loadingLabel = stringResource(R.string.root_loading_profile)
            CircularProgressIndicator(
                color = Brand.Accent, strokeWidth = 3.dp,
                modifier = Modifier.size(36.dp).align(Alignment.Center).semantics { contentDescription = loadingLabel },
            )
        } else {
            Column(Modifier.align(Alignment.Center), verticalArrangement = Arrangement.spacedBy(16.dp)) {
                Text(stringResource(R.string.root_profile_error), style = Brand.display(28, tracking = -0.03))
                ErrorText(error)
                PrimaryButton(stringResource(R.string.common_retry)) { scope.launch { session.refresh() } }
                TextButton(onClick = { session.useEmailInstead() }, modifier = Modifier.fillMaxWidth()) {
                    Text(stringResource(R.string.lock_use_email), fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = Brand.Ink)
                }
            }
        }
    }
}

@Composable
private fun MainNav(session: Session) {
    val controller = rememberNavController()
    var comments by remember { mutableStateOf<CommentsTarget?>(null) }
    val nav = remember(controller) { Nav(controller) { comments = it } }
    val entry by controller.currentBackStackEntryAsState()
    val current = entry?.destination?.route
    // La pestaña activa se queda en la última visitada (p. ej. Explorar → cafetería).
    var activeTab by rememberSaveable { mutableStateOf("inicio") }
    LaunchedEffect(current) { if (current in tabRoutes) activeTab = current!! }

    /** Contrato v10: tocar la pestaña activa → con pantallas empujadas regresa a su raíz; ya en la raíz, sube (y recarga). */
    fun selectTab(route: String) {
        if (route == "calificar") return nav.tab(route)
        when (com.spotmybrew.app.data.TabReselect.of(route, activeTab, pushed = current != route)) {
            com.spotmybrew.app.data.TabReselect.Switch -> nav.tab(route)
            com.spotmybrew.app.data.TabReselect.PopToRoot -> nav.popToTab(route)
            com.spotmybrew.app.data.TabReselect.ScrollToTop -> session.scrollTop[route] = (session.scrollTop[route] ?: 0) + 1
        }
    }

    var viewer by remember { mutableStateOf<Pair<List<PhotoItem>, Int>?>(null) }
    // Contrato v7: hoja "Enviar a…" (en el modo de ejemplo puede venir abierta).
    var sharing by remember { mutableStateOf<com.spotmybrew.app.data.Checkin?>(null) }
    LaunchedEffect(session.debugShare) { session.debugShare?.let { sharing = it; session.debugShare = null } }

    // Push tocado: abre su pantalla en cuanto hay navegación (en frío o con la app abierta).
    val pending = session.pendingTarget
    LaunchedEffect(pending) {
        if (pending != null) {
            session.pendingTarget = null
            nav.open(pending)
        }
    }

    // Link de spotmybrew.com (App Links): el slug del lugar o el public_id de la calificación se resuelven con el API.
    val pendingLink = session.pendingLink
    LaunchedEffect(pendingLink) {
        if (pendingLink != null) {
            session.pendingLink = null
            pendingLink.resolve(session.client.api)?.let { nav.open(it) }
        }
    }

    // Solo modo de ejemplo (debug): abre las pantallas pedidas.
    val debugRoutes = session.debugRoutes
    LaunchedEffect(debugRoutes) {
        if (debugRoutes.isNotEmpty()) {
            session.debugRoutes = emptyList()
            debugRoutes.forEach { nav.route(it) }
        }
    }

    // Chat en tiempo real: conectado mientras la app está visible.
    val chatLifecycle = LocalLifecycleOwner.current.lifecycle
    LaunchedEffect(chatLifecycle) {
        chatLifecycle.repeatOnLifecycle(Lifecycle.State.STARTED) {
            session.chat.start()
            try { kotlinx.coroutines.awaitCancellation() } finally { session.chat.stop() }
        }
    }

    // Pantalla previa al permiso de notificaciones: ya dentro (desbloqueada y con la pantalla principal), después
    // de la oferta de huella. Una sola vez, también para quien ya tenía sesión desde 1.2.
    val activity = LocalContext.current.let { Biometric.activity(it) }
    LaunchedEffect(session.offerBiometric) {
        if (session.offerBiometric) return@LaunchedEffect
        val rationale = Build.VERSION.SDK_INT >= 33 && activity != null &&
            ActivityCompat.shouldShowRequestPermissionRationale(activity, Manifest.permission.POST_NOTIFICATIONS)
        session.maybeOfferPush(rationale)
    }

    // Contrato v9: con la app al frente, "Lugares cerca de ti" sincroniza la preferencia y refresca (máx. cada 6 h).
    val nearbyContext = LocalContext.current.applicationContext
    val nearbyLifecycle = LocalLifecycleOwner.current.lifecycle
    LaunchedEffect(nearbyLifecycle) {
        nearbyLifecycle.repeatOnLifecycle(Lifecycle.State.RESUMED) {
            if (!com.spotmybrew.app.DebugHooks.mock) com.spotmybrew.app.nearby.NearbyMonitor.appBecameActive(nearbyContext)
        }
    }

    // Badge de avisos: al volver a la app y cada minuto mientras está al frente.
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    LaunchedEffect(lifecycle) {
        lifecycle.repeatOnLifecycle(Lifecycle.State.RESUMED) {
            while (true) {
                session.refreshUnread()
                delay(Notifications.POLL_MS)
            }
        }
    }

    Box(Modifier.fillMaxSize().background(Brand.Bg)) {
        CompositionLocalProvider(
            LocalPhotoViewer provides { photos, index -> viewer = photos to index },
            LocalComments provides { comments = it },
            com.spotmybrew.app.ui.components.LocalMyUsername provides session.username,
            com.spotmybrew.app.ui.components.LocalShare provides { sharing = it },
            // Contrato v11: tocar una @mención abre el perfil o el lugar.
            com.spotmybrew.app.ui.components.LocalMentionOpen provides { m ->
                when (m.type) {
                    "user" -> m.username?.let(nav::user)
                    "cafe" -> m.id?.let(nav::cafe)
                }
            },
        ) {
        NavHost(controller, startDestination = "inicio", modifier = Modifier.fillMaxSize()) {
            composable("inicio") { FeedScreen(session, nav) }
            composable("mensajes?folder={folder}", listOf(navArgument("folder") { defaultValue = "inbox" })) {
                InboxScreen(session, nav, if (it.arguments?.getString("folder") == "strangers") ChatFolder.Strangers else ChatFolder.Inbox)
            }
            composable("mensajes/nuevo") { NewConversationScreen(session, nav) }
            composable("chat/{id}", listOf(navArgument("id") { type = NavType.IntType })) { ChatScreen(session, nav, it.arguments!!.getInt("id")) }
            composable("chat/{id}/info", listOf(navArgument("id") { type = NavType.IntType })) { ChatInfoScreen(session, nav, it.arguments!!.getInt("id")) }
            composable("ajustes") { SettingsScreen(session, nav) }
            composable("sugerencias") { com.spotmybrew.app.ui.screens.SuggestionsScreen(session, nav) }
            composable("solicitudes") { com.spotmybrew.app.ui.screens.FollowRequestsScreen(session, nav) }
            composable("bloqueadas") { com.spotmybrew.app.ui.screens.BlockedAccountsScreen(session, nav) }
            composable("stories/archivo") { com.spotmybrew.app.ui.stories.StoryArchiveScreen(session, nav) }
            composable("explorar") { ExploreScreen(session, nav) }
            composable("mapa") { MapScreen(session, nav) }
            composable("avisos") { NotificationsScreen(session, nav) }
            composable("personas") { PeopleSearchScreen(session, nav) }
            composable("admin") { AdminScreen(session, nav) }
            composable("admin/{section}") { AdminSectionScreen(session, nav, it.arguments?.getString("section")) }
            composable("likes/{id}", listOf(navArgument("id") { type = NavType.IntType })) { LikesScreen(session, nav, it.arguments!!.getInt("id")) }
            composable("follows/{username}?followers={followers}", listOf(navArgument("followers") { type = NavType.BoolType; defaultValue = true })) {
                FollowsScreen(session, nav, it.arguments?.getString("username").orEmpty(), it.arguments!!.getBoolean("followers"))
            }
            composable("calificar") { WhereScreen(session, nav) }
            composable("agregar") { AddPlaceScreen(session, nav) }
            composable("buscar") { SearchScreen(session, nav) }
            composable("perfil") { ProfileScreen(session, nav, username = null) }
            composable("cafe/{id}", listOf(navArgument("id") { type = NavType.IntType })) {
                CafeScreen(session, nav, it.arguments!!.getInt("id"))
            }
            composable(
                CheckinDetail.ROUTE,
                listOf(
                    navArgument("id") { type = NavType.IntType },
                    navArgument("comments") { type = NavType.BoolType; defaultValue = false },
                    navArgument("cafeId") { type = NavType.IntType; defaultValue = -1 },
                ),
            ) {
                val args = it.arguments!!
                CheckinScreen(session, nav, args.getInt("id"), args.getBoolean("comments"), args.getInt("cafeId").takeIf { id -> id > 0 })
            }
            composable("user/{username}") { ProfileScreen(session, nav, it.arguments?.getString("username")) }
            composable(
                "rate?name={name}&address={address}&cafeId={cafeId}&placeId={placeId}&kind={kind}",
                listOf(
                    navArgument("name") { defaultValue = "" },
                    navArgument("address") { defaultValue = "" },
                    navArgument("cafeId") { type = NavType.IntType; defaultValue = -1 },
                    navArgument("placeId") { defaultValue = "" },
                    navArgument("kind") { defaultValue = "coffee" },
                ),
            ) {
                val args = it.arguments!!
                val target = RateTarget(
                    name = args.getString("name").orEmpty(),
                    address = args.getString("address")?.ifBlank { null },
                    cafeId = args.getInt("cafeId").takeIf { id -> id > 0 },
                    placeId = args.getString("placeId")?.ifBlank { null },
                    kind = Kind.of(args.getString("kind")),
                )
                RateScreen(session, nav, target)
            }
            composable(
                "done/{cafeId}/{count}?rating={rating}",
                listOf(
                    navArgument("cafeId") { type = NavType.IntType },
                    navArgument("count") { type = NavType.IntType },
                    navArgument("rating") { type = NavType.FloatType; defaultValue = 0f },
                ),
            ) {
                val args = it.arguments!!
                DoneScreen(session, nav, args.getInt("cafeId"), args.getInt("count"), args.getFloat("rating").toDouble())
            }
        }

        }

        if (!hidesNav(current) && session.storyViewer == null && !session.composingStory) {
            FloatingNav(
                active = activeTab,
                onTab = ::selectTab,
                modifier = Modifier.align(Alignment.BottomCenter),
            )
        }
        sharing?.let { ck -> com.spotmybrew.app.ui.components.ShareSheet(session, ck) { sharing = null } }
        // Contrato v7 §3: cámara de stories y visor (pantalla completa, encima de todo).
        if (session.composingStory) com.spotmybrew.app.ui.stories.StoryComposerScreen(session) { session.composingStory = false }
        session.editingCheckin?.let { c -> com.spotmybrew.app.ui.screens.EditCheckinScreen(session, c) { session.editingCheckin = null } }
        session.storyViewer?.let { s -> com.spotmybrew.app.ui.stories.StoryViewerScreen(session, nav, s) { session.storyViewer = null } }
        if (session.offerBiometric) BiometricOffer(session)
        comments?.let { target -> CommentsSheet(session, target, onUser = { comments = null; nav.user(it) }) { comments = null } }
        // Después de la huella (si se ofreció): la pantalla previa al permiso de notificaciones.
        if (session.offerPush && !session.offerBiometric) PushPromptScreen(session)
        viewer?.let { (photos, index) ->
            PhotoViewer(photos, index, onClose = { viewer = null }) { photo ->
                photo.checkin?.let { ck -> LikeButton(session, ck, onLikes = { id -> viewer = null; nav.likes(id) }, idle = Brand.Ink) }
            }
        }
    }
}

/** Barra flotante: píldora de 72 dp a 16 de los lados y 24 del fondo, con Calificar al centro. */
@Composable
private fun FloatingNav(active: String, onTab: (String) -> Unit, modifier: Modifier = Modifier) {
    val shape = RoundedCornerShape(36.dp)
    Row(
        modifier
            .windowInsetsPadding(WindowInsets.navigationBars)
            .padding(start = 16.dp, end = 16.dp, bottom = 24.dp)
            .fillMaxWidth()
            .height(72.dp)
            .clip(shape)
            .background(Brand.Card)
            .border(1.dp, Brand.Line, shape),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        leftTabs.forEach { NavTab(it, active == it.route, onTab) }
        Box(Modifier.weight(1f), contentAlignment = Alignment.Center) {
            val rateLabel = stringResource(R.string.root_rate)
            Box(
                Modifier
                    .size(56.dp)
                    .clip(CircleShape)
                    .background(Brand.Accent)
                    .clickable { onTab("calificar") }
                    .semantics { contentDescription = rateLabel; role = Role.Button },
                contentAlignment = Alignment.Center,
            ) {
                Icon(AppIcons.Plus, null, tint = Brand.OnAccent, modifier = Modifier.size(26.dp))
            }
        }
        rightTabs.forEach { NavTab(it, active == it.route, onTab) }
    }
}

@Composable
private fun androidx.compose.foundation.layout.RowScope.NavTab(tab: TabItem, selected: Boolean, onTab: (String) -> Unit) {
    val color = if (selected) Brand.Accent else Brand.Muted
    Column(
        Modifier
            .weight(1f)
            .fillMaxHeight()
            .clickable { onTab(tab.route) }
            .semantics { role = Role.Tab; this.selected = selected },
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(3.dp, Alignment.CenterVertically),
    ) {
        Icon(tab.icon, null, tint = color, modifier = Modifier.size(24.dp))
        Text(stringResource(tab.label), fontSize = 11.sp, fontWeight = if (selected) FontWeight.Bold else FontWeight.SemiBold, color = color)
    }
}

/** Una vez, justo después de entrar con el correo: ofrecer "Entrar con huella o rostro". */
@Composable
private fun BiometricOffer(session: Session) {
    val context = LocalContext.current
    ConfirmDialog(
        title = stringResource(R.string.bio_offer_title),
        text = stringResource(R.string.bio_offer_text),
        confirm = stringResource(R.string.bio_offer_enable),
        danger = false,
        dismiss = stringResource(R.string.bio_offer_later),
        onConfirm = {
            session.offerBiometric = false
            Biometric.activity(context)?.let { activity ->
                Biometric.enable(activity, session) { error -> error?.let { Toast.makeText(context, it, Toast.LENGTH_LONG).show() } }
            }
        },
        onDismiss = { session.offerBiometric = false },
    )
}
