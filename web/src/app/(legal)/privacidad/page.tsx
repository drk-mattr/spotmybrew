import type { Metadata } from "next";
import Link from "next/link";
import LegalPage, { Section, legal } from "@/components/LegalPage";
import { CONTACT_EMAIL } from "@/lib/copy";
import { getT } from "@/i18n/server";

export async function generateMetadata(): Promise<Metadata> {
  const t = await getT();
  return {
    title: t("legalPage.privacyTitle"),
    description: t("legalPage.privacyDescription"),
    alternates: { canonical: "/privacidad" },
  };
}

const TOC = [
  { id: "resumen", label: "En corto" },
  { id: "datos", label: "Qué datos usamos" },
  { id: "ubicacion", label: "Tu ubicación" },
  { id: "publico", label: "Qué es público" },
  { id: "cuenta-privada", label: "Cuenta privada y bloqueos" },
  { id: "mensajes", label: "Mensajes, stories y Destacadas" },
  { id: "sugerencias", label: "Sugerencias e invitaciones" },
  { id: "notificaciones", label: "Notificaciones" },
  { id: "cookies", label: "Cookies en la web" },
  { id: "para-que", label: "Para qué los usamos" },
  { id: "proveedores", label: "Con quién los compartimos" },
  { id: "conservacion", label: "Cuánto tiempo" },
  { id: "derechos", label: "Tus derechos y borrar tu cuenta" },
  { id: "edad", label: "Edad mínima" },
  { id: "seguridad", label: "Seguridad" },
  { id: "cambios", label: "Cambios y contacto" },
];

const mail = <a href={`mailto:${CONTACT_EMAIL}`}>{CONTACT_EMAIL}</a>;

export default async function PrivacidadPage() {
  return (
    <LegalPage
      eyebrow="PRIVACIDAD"
      title="Aviso de privacidad"
      lead="SpotMyBrew es una red social para calificar cafés y cervezas. Aquí explicamos, sin letra chiquita, qué datos usamos, para qué y cómo puedes borrarlos."
      updated={(await getT())("legal.privacyUpdated")}
      spanishOnly
      toc={TOC}
    >
      <Section id="resumen" title="En corto">
        <div className={`${legal.callout} ${legal.hot}`}>
          <ul>
            <li>Solo pedimos tu correo para que entres con un código. No usamos contraseñas.</li>
            <li>Tus calificaciones, notas, fotos, comentarios, reposts, @usuario y nombre son públicos: esa es la idea de la app. Si prefieres, haz tu cuenta privada y solo tus seguidores aprobados verán tus posts.</li>
            <li>Tus mensajes solo los ven las personas de esa conversación. Nuestro equipo no los lee, salvo un mensaje que alguien nos reporte.</li>
            <li>Tus stories las ven las personas con cuenta durante 24 horas; después pasan a tu Archivo, que solo ves tú, salvo las que guardes en una Destacada de tu perfil.</li>
            <li>Usamos tu ubicación solo si nos das permiso, para mostrarte lugares y contenido cerca, para verificar que estás en un lugar que das de alta y, si tú los prendes, para avisarte de lugares cerca. No guardamos un historial de dónde has estado.</li>
            <li>No mostramos anuncios, no vendemos tus datos y no te rastreamos en otras apps o sitios.</li>
            <li>Puedes borrar tu cuenta y todo lo tuyo desde la app en cualquier momento.</li>
          </ul>
        </div>
        <p>
          El responsable de tus datos es SpotMyBrew, con domicilio en Tijuana, Baja California, México. Para cualquier tema de privacidad escríbenos a {mail}.
        </p>
      </Section>

      <Section id="datos" title="Qué datos usamos">
        <div className={legal.tableWrap}>
          <table className={legal.table}>
            <thead>
              <tr>
                <th>DATO</th>
                <th>DE DÓNDE SALE</th>
              </tr>
            </thead>
            <tbody>
              <tr>
                <td>Correo electrónico</td>
                <td>Nos lo das al entrar. Lo usamos para mandarte el código de acceso y, si hace falta, para contestarte. Nunca se muestra a otras personas.</td>
              </tr>
              <tr>
                <td>@usuario y nombre</td>
                <td>Los eliges tú. Opcionalmente, una foto de perfil.</td>
              </tr>
              <tr>
                <td>Idioma y configuración</td>
                <td>El idioma que eliges (se guarda en tu cuenta para mostrarte la app, los correos y las notificaciones en ese idioma), qué notificaciones quieres recibir y si aceptas comentarios en tus posts.</td>
              </tr>
              <tr>
                <td>Calificaciones</td>
                <td>Cada check-in: el lugar, las estrellas, la bebida, tu nota y la foto que decidas subir, con su fecha.</td>
              </tr>
              <tr>
                <td>Comentarios, reposts y likes</td>
                <td>Los comentarios que escribes en calificaciones, las calificaciones que reposteas y a las que das like, con su fecha.</td>
              </tr>
              <tr>
                <td>Lugares y bebidas</td>
                <td>Los lugares que das de alta a mano (nombre, dirección y coordenadas del lugar) y las bebidas que agregas al menú.</td>
              </tr>
              <tr>
                <td>Reclamos de lugar</td>
                <td>Si reclamas un lugar como dueño o encargado: tu rol y, si quieres, un teléfono de contacto y un mensaje. Nuestro equipo los revisa para aprobar o rechazar el reclamo.</td>
              </tr>
              <tr>
                <td>Mensajes</td>
                <td>Lo que mandas por chat (texto, fotos, videos y calificaciones que compartes), en qué conversaciones estás y hasta qué mensaje has leído. Ver «Mensajes y stories».</td>
              </tr>
              <tr>
                <td>Stories</td>
                <td>Las fotos y videos cortos que publicas como story, con su texto y el lugar o bebida que etiquetes, quién vio cada una y cuándo, y las Destacadas que armas con ellas (nombre, portada y qué stories incluyen).</td>
              </tr>
              <tr>
                <td>Red social</td>
                <td>A quién sigues, quién te sigue, las solicitudes para seguir que mandas y recibes (si tu cuenta es privada), los lugares y bebidas que guardas en favoritos (solo tú los ves), los avisos que recibes, a quién bloqueaste, los reportes que envías, las sugerencias de gente que descartas y, si creaste tu cuenta con un link de invitación, quién te invitó.</td>
              </tr>
              <tr>
                <td>Notificaciones push</td>
                <td>Solo si las permites en tu teléfono: el identificador de notificaciones (token) de tu dispositivo, la plataforma, la versión de la app y el idioma. Ver «Notificaciones».</td>
              </tr>
              <tr>
                <td>Ubicación</td>
                <td>Solo si das permiso. Ver la sección siguiente.</td>
              </tr>
              <tr>
                <td>Datos técnicos</td>
                <td>Registros del servidor (dirección IP, fecha, tipo de dispositivo o navegador, la petición y errores) para que el servicio funcione, evitar abusos y corregir fallas. Tus sesiones guardan el nombre del dispositivo y la última vez que se usaron. También llevamos una bitácora de envío de notificaciones push (cuándo, a qué dispositivo y si falló), sin el texto del aviso, que se borra a los 90 días.</td>
              </tr>
            </tbody>
          </table>
        </div>
        <p>
          No pedimos tus contactos, tu fecha de nacimiento ni datos de pago, y tu teléfono solo si decides darlo al reclamar un lugar. La app usa la cámara, el micrófono y tus fotos solo cuando tú eliges tomar o subir una foto o un video. En la web usamos solo cookies propias y necesarias (ver «Cookies en la web»); no usamos cookies de publicidad ni de analítica.
        </p>
      </Section>

      <Section id="ubicacion" title="Tu ubicación">
        <p>
          La app y la web te piden permiso para usar tu ubicación (aproximada o precisa, según lo que elijas en tu teléfono o navegador). Si no das permiso, todo sigue funcionando: puedes buscar lugares por nombre.
        </p>
        <ul>
          <li>
            <strong>Lugares cerca de ti:</strong> mandamos tus coordenadas en ese momento a nuestro servidor y a Google Places para encontrar cafés y cervecerías cercanos y calcular a qué distancia están.
          </li>
          <li>
            <strong>Contenido cerca de ti:</strong> usamos tu ubicación del momento para incluir en Inicio las calificaciones y stories de lugares cercanos.
          </li>
          <li>
            <strong>Sugerencias de gente:</strong> usamos tu ubicación aproximada del momento (o la de tu última calificación) para sugerirte personas que califican cerca. A ellas no les mostramos dónde estás.
          </li>
          <li>
            <strong>Dar de alta un lugar:</strong> verificamos que estés a menos de 300 metros del lugar que agregas, para evitar lugares falsos.
          </li>
          <li>
            <strong>Avisos de lugares cerca (opcional):</strong> si prendes «Lugares cerca de ti» en <strong>Configuración → Notificaciones</strong> (viene apagado), la app te pide permiso de ubicación «Siempre» (en iPhone) o «Permitir todo el tiempo» (en Android) y usa tu ubicación en segundo plano <strong>en tu teléfono</strong>, aunque la app esté cerrada, para avisarte cuando pases cerca de tus favoritos, de lugares donde calificaron personas que sigues o de lo mejor calificado de la zona (máximo un aviso al día). Ese cálculo se hace en el teléfono: a nuestro servidor solo llega una ubicación aproximada (redondeada a ~1 km) para bajar la lista de lugares cercanos, y no la guardamos. Lo apagas cuando quieras en el mismo interruptor o quitando el permiso en los Ajustes del teléfono.
          </li>
        </ul>
        <p>
          No guardamos tu ubicación ni un historial de dónde has estado. Lo único que se guarda son las coordenadas de los lugares que das de alta, que son públicas en el mapa. En la web, tu ubicación aproximada (redondeada a ~1 km) se queda en una cookie de tu navegador para mostrarte lo cercano, no en nuestra base de datos. Solo usamos tu ubicación en segundo plano si prendes los avisos de lugares cerca en la app, como se explica arriba.
        </p>
      </Section>

      <Section id="publico" title="Qué es público">
        <p>
          SpotMyBrew es una red social abierta: cualquiera, incluso sin cuenta, puede ver tu @usuario, nombre, foto de perfil, tus calificaciones con su nota y foto, cuántos lugares has descubierto y a cuántas personas sigues y te siguen. Piénsalo antes de publicar algo. Tu correo nunca es público. Si haces tu cuenta privada, esto cambia como se explica en «Cuenta privada y bloqueos».
        </p>
        <ul>
          <li>
            <strong>Comentarios:</strong> son públicos junto con la calificación donde los escribes. Los comentarios en tus posts están activados de inicio; puedes apagarlos en <strong>Configuración → Privacidad</strong> y borrar los comentarios que dejen en tus posts.
          </li>
          <li>
            <strong>Reposts y likes:</strong> tus reposts aparecen en tu perfil y en el feed de quien te sigue, y cualquiera puede ver quién dio like a una calificación.
          </li>
          <li>
            <strong>No son públicos:</strong> tus mensajes, tus favoritos, tu Archivo de stories, a quién bloqueaste, los reportes que envías, las sugerencias que descartas y quién te invitó.
          </li>
        </ul>
      </Section>

      <Section id="cuenta-privada" title="Cuenta privada y bloqueos">
        <h3>Cuenta privada</h3>
        <ul>
          <li>Las cuentas nuevas empiezan públicas. Puedes hacer la tuya privada (o volverla pública) cuando quieras en <strong>Configuración → Privacidad → Cuenta privada</strong>.</li>
          <li>
            Con tu cuenta privada, quien no te sigue solo ve tu foto, nombre, @usuario y tus números (calificaciones, lugares, seguidores y siguiendo). <strong>No ve</strong> tus posts, fotos, reposts, stories, Destacadas ni tus listas de seguidores y siguiendo, y tus calificaciones no le salen en el feed, en la ficha de los lugares ni en las búsquedas. Tus favoritos siempre los ves solo tú.
          </li>
          <li>
            <strong>Tus calificaciones siguen contando</strong> para el promedio, el número de calificaciones y el ranking de los lugares, pero de forma anónima: quien no te sigue no ve que fuiste tú ni tu foto.
          </li>
          <li>Los comentarios que escribes en posts de otras personas se siguen viendo con tu nombre junto a ese post, porque el post es de la otra persona.</li>
          <li>Si alguien comparte por mensaje una calificación tuya con quien no te sigue, esa persona ve «Post no disponible».</li>
          <li>Tu cuenta sigue saliendo en búsquedas y sugerencias de gente, con un candado.</li>
          <li>Nuestro equipo de moderación puede ver el contenido de una cuenta privada para revisar reportes.</li>
        </ul>
        <h3>Solicitudes para seguirte</h3>
        <ul>
          <li>Si tu cuenta es privada, seguirte se vuelve una <strong>solicitud</strong> que tú aceptas o rechazas desde tus avisos. Quien ya te seguía antes se queda.</li>
          <li>Te avisamos cuando alguien quiere seguirte (puedes apagar ese aviso en Configuración → Notificaciones) y le avisamos a la otra persona solo si aceptas. Si rechazas, no le avisamos.</li>
          <li>Quien mandó la solicitud la puede cancelar. Si vuelves tu cuenta pública, se aceptan todas las solicitudes pendientes.</li>
        </ul>
        <h3>Cuentas bloqueadas</h3>
        <ul>
          <li>Si bloqueas a alguien, no puede ver tu perfil ni escribirte, dejan de seguirse los dos y se borran las solicitudes pendientes entre ustedes. No le avisamos.</li>
          <li>La lista de a quién bloqueaste solo la ves tú, en <strong>Configuración → Privacidad → Cuentas bloqueadas</strong>, y desde ahí puedes desbloquear.</li>
        </ul>
      </Section>

      <Section id="mensajes" title="Mensajes y stories">
        <h3>Mensajes</h3>
        <ul>
          <li>Guardamos el contenido de tus chats (texto, fotos, videos y calificaciones que compartes), directos y de grupo, para poder entregarlo y que veas tu historial. Solo lo ven las personas de esa conversación; en un grupo, quien entra ve los mensajes desde que entró.</li>
          <li>
            <strong>Nuestro equipo no lee tus mensajes.</strong> La única excepción es un mensaje que alguien nos reporta: el equipo de moderación ve ese mensaje para revisarlo. Los mensajes van cifrados en el camino (HTTPS) y se guardan en nuestros servidores; no tienen cifrado de extremo a extremo.
          </li>
          <li>En los chats directos la otra persona ve hasta qué mensaje leíste («Visto»), y mientras escribes los demás ven «escribiendo…» (eso último no se guarda).</li>
          <li>Los mensajes de gente que no sigues llegan a la pestaña <strong>Desconocidos</strong>; si contestas, la conversación pasa a tu bandeja. Puedes bloquear o reportar a quien te escriba.</li>
          <li>Si borras un mensaje, se borra su contenido (texto, foto o video) y en el chat queda «Mensaje eliminado».</li>
          <li>Si borras tu cuenta, se borra el contenido de tus mensajes, pero en los chats de los demás queda el lugar como «Usuario eliminado · Mensaje eliminado».</li>
        </ul>
        <h3>Stories</h3>
        <ul>
          <li>Tus stories (fotos y videos cortos) las puede ver cualquier persona con cuenta en SpotMyBrew durante 24 horas, por ejemplo quien te sigue o quien está cerca del lugar que etiquetaste. Sin cuenta no se ven.</li>
          <li>Después de 24 horas dejan de verse y pasan a tu <strong>Archivo</strong>, que solo ves tú, hasta que las borres. Puedes borrar una story en cualquier momento.</li>
          <li>Registramos quién vio cada story y a qué hora, y eso solo se lo mostramos a ti, su autor. Si tú ves la story de alguien, esa persona puede ver que la viste.</li>
          <li>Si respondes a una story, tu respuesta le llega a su autor como mensaje.</li>
        </ul>
        <h3>Destacadas</h3>
        <ul>
          <li>Puedes guardar stories tuyas (vivas o de tu Archivo) en <strong>Destacadas</strong>: colecciones con nombre que quedan fijas en tu perfil. Lo que pongas en una Destacada lo pueden ver las personas con cuenta en SpotMyBrew aunque ya hayan pasado las 24 horas. Sin cuenta no se ven.</li>
          <li>Ver una story desde una Destacada no cuenta como vista y no se puede responder.</li>
          <li>Puedes quitar una story de una Destacada, cambiarle el nombre o la portada, o borrar la Destacada cuando quieras (las stories se quedan en tu Archivo). Si borras una story, sale de todas tus Destacadas.</li>
        </ul>
      </Section>

      <Section id="sugerencias" title="Sugerencias e invitaciones">
        <h3>Sugerencias de gente a seguir</h3>
        <p>
          Para sugerirte personas usamos a quién sigues (y a quién siguen ellos), los lugares donde calificas y tu ubicación aproximada (la del momento, si das permiso, o la de tu última calificación). Junto a cada sugerencia te decimos por qué sale, por ejemplo «Lo siguen @ana y 3 más» o «Cerca de ti». No le mostramos a nadie tu ubicación ni los lugares donde has estado más allá de tus calificaciones, que ya son públicas. Puedes descartar una sugerencia con ✕ y no vuelve a salir en 90 días.
        </p>
        <p>
          Tú también puedes salir como sugerencia para otras personas, igual que ya apareces en búsquedas y en las listas de seguidores. Si bloqueas a alguien, ninguno de los dos le sale sugerido al otro.
        </p>
        <h3>Invitaciones</h3>
        <ul>
          <li>Tu link de invitación (spotmybrew.com/i/tu-usuario) muestra tu nombre, tu foto y tus números públicos.</li>
          <li>Si alguien crea su cuenta con tu link, guardamos que tú lo invitaste, esa persona empieza a seguirte y te avisamos. Si tú llegaste con el link de alguien, guardamos quién te invitó y empiezas a seguir a esa persona (puedes dejar de seguirla cuando quieras).</li>
          <li>Solo te mostramos cuántas personas se unieron con tu link. Quién invitó a quién no es público.</li>
          <li>En la web, al abrir un link de invitación guardamos el @usuario de quien te invitó en la cookie <strong>smb_ref</strong> por 30 días (ver «Cookies en la web»).</li>
        </ul>
      </Section>

      <Section id="notificaciones" title="Notificaciones">
        <p>
          Si permites las notificaciones en tu teléfono, guardamos el identificador (token) que Apple (en iPhone) o Google (en Android) le da a tu dispositivo, la plataforma, la versión de la app y tu idioma, para mandarte los avisos que tengas activados. Puedes elegir cada tipo (seguidores, solicitudes para seguirte, amigos que se unen con tu invitación, likes, comentarios, reposts, publicaciones de amigos, mensajes y reclamos de lugar) en <strong>Configuración → Notificaciones</strong>, o apagarlas todas desde los ajustes de tu teléfono.
        </p>
        <p>
          El token se borra al cerrar sesión en ese dispositivo, al borrar tu cuenta o cuando Apple o Google nos dicen que ya no es válido. Guardamos una bitácora de envíos (cuándo, a qué dispositivo y si falló, sin el texto del aviso) para encontrar y corregir fallas; cada registro se borra a los 90 días.
        </p>
        <p>
          Los avisos de <strong>lugares cerca de ti</strong> son distintos: los genera tu propio teléfono, no nuestro servidor, así que no pasan por esa bitácora. Vienen apagados y llega como máximo uno al día.
        </p>
      </Section>

      <Section id="cookies" title="Cookies en la web">
        <p>En spotmybrew.com usamos solo estas cookies propias, necesarias para que el sitio funcione:</p>
        <ul>
          <li>
            <strong>smb_token</strong>: mantiene tu sesión abierta. Solo existe si entras a tu cuenta y el código de la página no puede leerla (httpOnly).
          </li>
          <li>
            <strong>smb_loc</strong>: tu ubicación aproximada, redondeada a ~1 km, solo si das permiso de ubicación, para mostrarte lo que está cerca desde el servidor. Se queda en tu navegador y no la guardamos en nuestra base de datos.
          </li>
          <li>
            <strong>smb_locale</strong>: el idioma que elegiste.
          </li>
          <li>
            <strong>smb_ref</strong>: solo si abres un link de invitación (spotmybrew.com/i/…) sin haber entrado: el @usuario de quien te invitó, para avisarle y que lo sigas si creas tu cuenta. Dura 30 días, el código de la página no puede leerla (httpOnly) y se borra al entrar.
          </li>
        </ul>
        <p>No usamos cookies de publicidad, de analítica ni de terceros. Puedes borrarlas desde tu navegador; si borras smb_token se cierra tu sesión.</p>
      </Section>

      <Section id="para-que" title="Para qué los usamos">
        <ul>
          <li>Darte acceso a tu cuenta con un código por correo.</li>
          <li>Mostrar tus calificaciones, fotos, comentarios y reposts, armar el ranking de cada lugar y tu feed de Inicio.</li>
          <li>Entregar tus mensajes, mostrar tus stories y Destacadas, y decirte quién vio tus stories.</li>
          <li>Sugerirte gente a seguir y registrar las invitaciones (quién invitó a quién).</li>
          <li>Mostrarte lugares y contenido cerca, y verificar los lugares que se agregan.</li>
          <li>Revisar los reclamos de lugares.</li>
          <li>Avisarte, en la app y con notificaciones push si las permites, cuando te siguen, alguien se une con tu invitación, dan like, comentan o repostean lo tuyo, publica un amigo, te escriben o hay novedades de tu reclamo.</li>
          <li>Mostrarte la app, los correos y las notificaciones en tu idioma.</li>
          <li>Moderar contenido: revisar reportes, quitar lo que rompa los <Link href="/terminos">Términos</Link> y prevenir spam y abusos.</li>
          <li>Mantener el servicio seguro y funcionando, y cumplir con la ley.</li>
        </ul>
        <p>
          No usamos tus datos para publicidad, no hacemos perfiles para terceros y no tomamos decisiones automáticas sobre ti. Tampoco usamos tus datos para rastrearte entre apps o sitios de otras empresas.
        </p>
      </Section>

      <Section id="proveedores" title="Con quién los compartimos">
        <p>No vendemos ni rentamos tus datos. Los compartimos solo con proveedores que nos ayudan a operar el servicio, que los tratan por cuenta nuestra:</p>
        <div className={legal.tableWrap}>
          <table className={legal.table}>
            <thead>
              <tr>
                <th>PROVEEDOR</th>
                <th>PARA QUÉ</th>
              </tr>
            </thead>
            <tbody>
              <tr>
                <td>DigitalOcean</td>
                <td>Servidores y base de datos donde vive tu cuenta (Estados Unidos).</td>
              </tr>
              <tr>
                <td>Cloudflare</td>
                <td>Sirve el sitio web y guarda las fotos y videos de calificaciones, mensajes y stories (Cloudflare R2).</td>
              </tr>
              <tr>
                <td>Apple (APNs) y Google (Firebase Cloud Messaging)</td>
                <td>Entregan las notificaciones push en iPhone y en Android, respectivamente (reciben el token del dispositivo y el texto del aviso).</td>
              </tr>
              <tr>
                <td>Google Places</td>
                <td>Búsqueda de lugares y lugares cercanos (recibe el texto que buscas o las coordenadas del momento).</td>
              </tr>
              <tr>
                <td>Resend</td>
                <td>Envío del correo con tu código de acceso.</td>
              </tr>
              <tr>
                <td>Mapas</td>
                <td>Los mosaicos del mapa vienen de CARTO/OpenStreetMap en la web y Android, y de Apple Maps en iPhone. Reciben datos técnicos como tu IP, como cualquier recurso de internet.</td>
              </tr>
            </tbody>
          </table>
        </div>
        <p>
          Algunos de estos proveedores están fuera de México, principalmente en Estados Unidos; al usar SpotMyBrew aceptas esta transferencia, necesaria para darte el servicio. También podemos compartir datos si una autoridad competente lo exige conforme a la ley.
        </p>
      </Section>

      <Section id="conservacion" title="Cuánto tiempo los guardamos">
        <ul>
          <li>Tu cuenta y lo que publicas: mientras tengas cuenta. Si borras un check-in, se borra con su foto, sus comentarios, likes y reposts.</li>
          <li>Mensajes: mientras exista la conversación, hasta que los borres o borres tu cuenta.</li>
          <li>Stories: se ven 24 horas y después se quedan en tu Archivo hasta que las borres o borres tu cuenta; la lista de quién las vio se borra con cada story.</li>
          <li>Destacadas: hasta que las borres o borres tu cuenta.</li>
          <li>Quién te invitó: mientras tengas cuenta. Las sugerencias que descartas: mientras tengas cuenta (después de 90 días pueden volver a salir).</li>
          <li>La bitácora de envíos de notificaciones push: 90 días.</li>
          <li>El token de notificaciones: hasta que cierres sesión en ese dispositivo, borres tu cuenta o deje de ser válido.</li>
          <li>Los reclamos de lugares: mientras tengas cuenta, como registro de quién administra cada lugar.</li>
          <li>Los códigos de acceso vencen a los 10 minutos.</li>
          <li>Los registros técnicos del servidor se guardan por poco tiempo (normalmente menos de 30 días).</li>
          <li>Los reportes se guardan mientras sirvan para moderar y prevenir abusos.</li>
          <li>Las copias de seguridad automáticas de la base de datos se reemplazan solas en un plazo corto; lo que borras desaparece de ellas al rotarse.</li>
        </ul>
      </Section>

      <Section id="derechos" title="Tus derechos y cómo borrar tu cuenta">
        <p>
          Puedes acceder a tus datos, corregirlos, cancelarlos u oponerte a su uso (derechos ARCO), así como retirar tu consentimiento. Casi todo lo puedes hacer tú mismo en la app: editar tu @usuario, borrar check-ins, comentarios, mensajes y stories, cambiar tu configuración y borrar tu cuenta.
        </p>
        <div className={legal.callout}>
          <h3 style={{ marginTop: 0 }}>Borrar tu cuenta</h3>
          <p>
            En la app o en la web: <strong>Configuración → Cuenta → Eliminar mi cuenta</strong> (o <strong>Perfil → Editar</strong>), y escribe ELIMINAR para confirmar. Se borran de inmediato tu perfil, correo, calificaciones, notas, fotos, comentarios, reposts, likes, follows, favoritos, stories (con quién las vio) y Destacadas, reclamos, avisos, reportes, bloqueos, dispositivos para notificaciones y sesiones. Sales de todas tus conversaciones y se borra el contenido de tus mensajes; en los chats de los demás queda «Usuario eliminado · Mensaje eliminado». Los lugares y bebidas que diste de alta se quedan en el mapa sin tu nombre.
          </p>
          <p>
            Si ya no tienes acceso a la app, escríbenos desde el correo de tu cuenta a {mail} con el asunto “Eliminar mi cuenta” y la borramos en un máximo de 30 días.
          </p>
        </div>
        <p>Para cualquier otra solicitud escríbenos a {mail}; te contestamos en un máximo de 20 días hábiles.</p>
      </Section>

      <Section id="edad" title="Edad mínima">
        <p>
          SpotMyBrew incluye contenido sobre bebidas alcohólicas, así que es <strong>solo para mayores de 18 años</strong> (la mayoría de edad para consumir alcohol en México). No recopilamos a sabiendas datos de menores; si detectamos una cuenta de alguien menor de 18 años, la borramos.
        </p>
      </Section>

      <Section id="seguridad" title="Seguridad">
        <p>
          Toda la comunicación va cifrada (HTTPS). No usamos contraseñas: entras con un código de un solo uso que vence en 10 minutos, y guardamos los códigos y las sesiones cifrados (como hash), no en claro. Ningún sistema es perfecto, pero si detectamos un problema que afecte tus datos te avisaremos.
        </p>
      </Section>

      <Section id="cambios" title="Cambios y contacto">
        <p>
          Si cambiamos este aviso, publicaremos la nueva versión aquí con su fecha, y si el cambio es importante te avisaremos en la app. Dudas: {mail} · <Link href="/soporte">Soporte</Link>.
        </p>
      </Section>
    </LegalPage>
  );
}
