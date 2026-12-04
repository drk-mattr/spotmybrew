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
      updated={(await getT())("legal.updated")}
      spanishOnly
      toc={TOC}
    >
      <Section id="resumen" title="En corto">
        <div className={`${legal.callout} ${legal.hot}`}>
          <ul>
            <li>Solo pedimos tu correo para que entres con un código. No usamos contraseñas.</li>
            <li>Tus calificaciones, notas, fotos, @usuario y nombre son públicos: esa es la idea de la app.</li>
            <li>Usamos tu ubicación solo si nos das permiso, para mostrarte lugares cerca y para verificar que estás en un lugar que das de alta. No guardamos un historial de dónde has estado.</li>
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
                <td>Calificaciones</td>
                <td>Cada check-in: el lugar, las estrellas, la bebida, tu nota y la foto que decidas subir, con su fecha.</td>
              </tr>
              <tr>
                <td>Lugares y bebidas</td>
                <td>Los lugares que das de alta a mano (nombre, dirección y coordenadas del lugar) y las bebidas que agregas al menú.</td>
              </tr>
              <tr>
                <td>Red social</td>
                <td>A quién sigues, quién te sigue, los avisos que recibes, a quién bloqueaste y los reportes que envías.</td>
              </tr>
              <tr>
                <td>Ubicación</td>
                <td>Solo si das permiso. Ver la sección siguiente.</td>
              </tr>
              <tr>
                <td>Datos técnicos</td>
                <td>Registros del servidor (dirección IP, fecha, tipo de dispositivo o navegador, la petición y errores) para que el servicio funcione, evitar abusos y corregir fallas. Tus sesiones guardan el nombre del dispositivo y la última vez que se usaron.</td>
              </tr>
            </tbody>
          </table>
        </div>
        <p>
          No pedimos tu teléfono, tus contactos, tu fecha de nacimiento ni datos de pago. En la web usamos una sola cookie, necesaria para mantener tu sesión; no usamos cookies de publicidad ni de analítica.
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
            <strong>Dar de alta un lugar:</strong> verificamos que estés a menos de 300 metros del lugar que agregas, para evitar lugares falsos.
          </li>
        </ul>
        <p>
          No guardamos tu ubicación ni un historial de dónde has estado. Lo único que se guarda son las coordenadas de los lugares que das de alta, que son públicas en el mapa. No usamos tu ubicación en segundo plano.
        </p>
      </Section>

      <Section id="publico" title="Qué es público">
        <p>
          SpotMyBrew es una red social abierta: cualquiera, incluso sin cuenta, puede ver tu @usuario, nombre, foto de perfil, tus calificaciones con su nota y foto, cuántos lugares has descubierto y a cuántas personas sigues y te siguen. Piénsalo antes de publicar algo. Tu correo nunca es público.
        </p>
      </Section>

      <Section id="para-que" title="Para qué los usamos">
        <ul>
          <li>Darte acceso a tu cuenta con un código por correo.</li>
          <li>Mostrar tus calificaciones y fotos, armar el ranking de cada lugar y el feed de tus amigos.</li>
          <li>Mostrarte lugares cerca y verificar los lugares que se agregan.</li>
          <li>Avisarte cuando alguien te sigue.</li>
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
                <td>Sirve el sitio web y guarda las fotos (Cloudflare R2).</td>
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
          <li>Tu cuenta y lo que publicas: mientras tengas cuenta. Si borras un check-in, se borra con su foto.</li>
          <li>Los códigos de acceso vencen a los 10 minutos.</li>
          <li>Los registros técnicos del servidor se guardan por poco tiempo (normalmente menos de 30 días).</li>
          <li>Los reportes se guardan mientras sirvan para moderar y prevenir abusos.</li>
          <li>Las copias de seguridad automáticas de la base de datos se reemplazan solas en un plazo corto; lo que borras desaparece de ellas al rotarse.</li>
        </ul>
      </Section>

      <Section id="derechos" title="Tus derechos y cómo borrar tu cuenta">
        <p>
          Puedes acceder a tus datos, corregirlos, cancelarlos u oponerte a su uso (derechos ARCO), así como retirar tu consentimiento. Casi todo lo puedes hacer tú mismo en la app: editar tu @usuario, borrar check-ins y borrar tu cuenta.
        </p>
        <div className={legal.callout}>
          <h3 style={{ marginTop: 0 }}>Borrar tu cuenta</h3>
          <p>
            En la app o en la web: <strong>Perfil → Editar → Eliminar mi cuenta</strong>, y escribe ELIMINAR para confirmar. Se borran de inmediato tu perfil, correo, calificaciones, notas, fotos, follows, avisos, reportes, bloqueos y sesiones. Los lugares y bebidas que diste de alta se quedan en el mapa sin tu nombre.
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
