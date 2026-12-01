package com.spotmybrew.app.ui

import android.net.Uri
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AddCircle
import androidx.compose.material.icons.outlined.Explore
import androidx.compose.material.icons.outlined.Home
import androidx.compose.material.icons.outlined.Person
import androidx.compose.material3.Icon
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationBarItemDefaults
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.navigation.NavGraph.Companion.findStartDestination
import androidx.navigation.NavHostController
import androidx.navigation.NavType
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.currentBackStackEntryAsState
import androidx.navigation.compose.rememberNavController
import androidx.navigation.navArgument
import com.spotmybrew.app.Session
import com.spotmybrew.app.data.RateTarget
import com.spotmybrew.app.ui.screens.CafeScreen
import com.spotmybrew.app.ui.screens.DoneScreen
import com.spotmybrew.app.ui.screens.ExploreScreen
import com.spotmybrew.app.ui.screens.FeedScreen
import com.spotmybrew.app.ui.screens.LoginScreen
import com.spotmybrew.app.ui.screens.ProfileScreen
import com.spotmybrew.app.ui.screens.RateScreen
import com.spotmybrew.app.ui.screens.UsernameScreen
import com.spotmybrew.app.ui.screens.WhereScreen

private data class TabItem(val route: String, val label: String, val icon: ImageVector)

private val tabs = listOf(
    TabItem("inicio", "Inicio", Icons.Outlined.Home),
    TabItem("explorar", "Explorar", Icons.Outlined.Explore),
    TabItem("calificar", "Calificar", Icons.Filled.AddCircle),
    TabItem("perfil", "Perfil", Icons.Outlined.Person),
)

/** Navegación entre pantallas, con helpers para no repetir rutas. */
class Nav(val controller: NavHostController) {
    fun cafe(id: Int) = controller.navigate("cafe/$id")
    fun user(username: String) = controller.navigate("user/${Uri.encode(username)}")
    fun rate(target: RateTarget) = controller.navigate(
        "rate?name=${Uri.encode(target.name)}&address=${Uri.encode(target.address ?: "")}" +
            "&cafeId=${target.cafeId ?: -1}&placeId=${Uri.encode(target.placeId ?: "")}"
    )
    fun done(cafeId: Int, count: Int) = controller.navigate("done/$cafeId/$count")
    fun tab(route: String) = controller.navigate(route) {
        popUpTo(controller.graph.findStartDestination().id) { saveState = true }
        launchSingleTop = true
        restoreState = true
    }
    fun home() = controller.navigate("inicio") { popUpTo(0) }
    fun back() = controller.popBackStack()
}

@Composable
fun SpotMyBrewRoot(session: Session) {
    SpotMyBrewTheme {
        LaunchedEffect(session.signedIn) { session.refresh() }
        when {
            !session.signedIn -> LoginScreen(session)
            session.needsUsername -> UsernameScreen(session)
            else -> MainNav(session)
        }
    }
}

@Composable
private fun MainNav(session: Session) {
    val controller = rememberNavController()
    val nav = Nav(controller)
    val entry by controller.currentBackStackEntryAsState()
    val current = entry?.destination?.route

    Scaffold(
        containerColor = Brand.Bg,
        bottomBar = {
            NavigationBar(containerColor = Brand.Card) {
                tabs.forEach { tab ->
                    NavigationBarItem(
                        selected = current == tab.route,
                        onClick = { nav.tab(tab.route) },
                        icon = { Icon(tab.icon, contentDescription = null) },
                        label = { Text(tab.label) },
                        colors = NavigationBarItemDefaults.colors(selectedIconColor = Brand.Accent, selectedTextColor = Brand.Accent),
                    )
                }
            }
        },
    ) { padding ->
        NavHost(controller, startDestination = "inicio", modifier = Modifier.padding(padding)) {
            composable("inicio") { FeedScreen(session, nav) }
            composable("explorar") { ExploreScreen(session, nav) }
            composable("calificar") { WhereScreen(session, nav) }
            composable("perfil") { ProfileScreen(session, nav, username = null) }
            composable("cafe/{id}", listOf(navArgument("id") { type = NavType.IntType })) {
                CafeScreen(session, nav, it.arguments!!.getInt("id"))
            }
            composable("user/{username}") { ProfileScreen(session, nav, it.arguments?.getString("username")) }
            composable(
                "rate?name={name}&address={address}&cafeId={cafeId}&placeId={placeId}",
                listOf(
                    navArgument("name") { defaultValue = "" },
                    navArgument("address") { defaultValue = "" },
                    navArgument("cafeId") { type = NavType.IntType; defaultValue = -1 },
                    navArgument("placeId") { defaultValue = "" },
                ),
            ) {
                val args = it.arguments!!
                val target = RateTarget(
                    name = args.getString("name").orEmpty(),
                    address = args.getString("address")?.ifBlank { null },
                    cafeId = args.getInt("cafeId").takeIf { id -> id > 0 },
                    placeId = args.getString("placeId")?.ifBlank { null },
                )
                RateScreen(session, nav, target)
            }
            composable(
                "done/{cafeId}/{count}",
                listOf(navArgument("cafeId") { type = NavType.IntType }, navArgument("count") { type = NavType.IntType }),
            ) {
                DoneScreen(session, nav, it.arguments!!.getInt("cafeId"), it.arguments!!.getInt("count"))
            }
        }
    }
}
