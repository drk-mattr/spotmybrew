import type { Metadata } from "next";
import Link from "next/link";
import LegalPage, { Section, legal } from "@/components/LegalPage";
import { CONTACT_EMAIL } from "@/lib/copy";
import { getT } from "@/i18n/server";

export async function generateMetadata(): Promise<Metadata> {
  const t = await getT();
  return {
    title: t("legalPage.termsTitle"),
    description: t("legalPage.termsDescription"),
    alternates: { canonical: "/terminos" },
  };
}

const TOC = [
  { id: "aceptacion", label: "Aceptación" },
  { id: "edad", label: "Solo mayores de 18" },
  { id: "cuenta", label: "Tu cuenta" },
  { id: "contenido", label: "Tu contenido" },
  { id: "reglas", label: "Reglas de la comunidad" },
  { id: "mensajes", label: "Mensajes y stories" },
  { id: "moderacion", label: "Reportes y moderación" },
  { id: "alcohol", label: "Consumo responsable" },
  { id: "servicio", label: "El servicio" },
  { id: "terminar", label: "Cerrar tu cuenta" },
  { id: "ley", label: "Ley aplicable y contacto" },
];

const mail = <a href={`mailto:${CONTACT_EMAIL}`}>{CONTACT_EMAIL}</a>;

export default async function TerminosPage() {
  return (
    <LegalPage
      eyebrow="TÉRMINOS"
      title="Términos de uso"
      lead="Las reglas para usar SpotMyBrew en la app de iPhone, Android y en spotmybrew.com. Son cortas a propósito: léelas."
      updated={(await getT())("legal.updated")}
      spanishOnly
      toc={TOC}
    >
      <Section id="aceptacion" title="Aceptación">
        <p>
          Al crear una cuenta o usar SpotMyBrew aceptas estos términos y el <Link href="/privacidad">Aviso de privacidad</Link>. Si no estás de acuerdo, no uses el servicio.
        </p>
      </Section>

      <Section id="edad" title="Solo mayores de 18 años">
        <p>
          SpotMyBrew trata sobre cafés y también sobre cervezas y otros lugares donde se sirve alcohol. Para usarlo debes tener <strong>18 años o más</strong>, la edad legal para consumir alcohol en México, o la que marque la ley de tu país si es mayor. Al crear tu cuenta confirmas que cumples con esa edad. Borraremos las cuentas de menores.
        </p>
      </Section>

      <Section id="cuenta" title="Tu cuenta">
        <ul>
          <li>Entras con un código que te mandamos al correo. Cuida el acceso a tu correo: quien lo tenga puede entrar a tu cuenta.</li>
          <li>Una cuenta por persona. No te hagas pasar por otra persona, marca o lugar, y no uses un @usuario ofensivo o engañoso.</li>
          <li>Eres responsable de lo que se haga desde tu cuenta.</li>
        </ul>
      </Section>

      <Section id="contenido" title="Tu contenido">
        <p>
          Lo que publicas (calificaciones, notas, fotos, comentarios, stories, mensajes, lugares y bebidas) sigue siendo tuyo. Para poder mostrarlo nos das un permiso gratuito, mundial y no exclusivo para guardarlo, mostrarlo, adaptarlo (por ejemplo, reducir el tamaño de una foto) y usarlo para calcular rankings y promedios, mientras esté publicado. Los promedios de los lugares que se calcularon con tus calificaciones se recalculan sin ellas cuando las borras.
        </p>
        <p>Solo sube fotos, videos y textos que sean tuyos o que tengas derecho a publicar, y que reflejen tu experiencia real.</p>
        <p>
          <strong>Cuenta privada.</strong> Puedes hacer tu cuenta privada en Configuración → Privacidad: tus posts, fotos, reposts, stories, Destacadas y tus listas de seguidores y siguiendo solo los ven las personas que tú apruebas (seguirte se vuelve una solicitud que aceptas o rechazas). Aun así, tus calificaciones siguen contando, sin tu nombre, para el promedio y el ranking de los lugares. Si la vuelves pública, se aceptan las solicitudes pendientes.
        </p>
        <p>
          Cuando reposteas o mandas por chat la calificación de otra persona, sigue siendo suya: se muestra con su nombre y, si la borra, deja de verse también donde la compartiste. No la copies ni la presentes como tuya, ni la compartas para acosar o exhibir a alguien. Los comentarios que dejas en el post de alguien se muestran con ese post, y su autor puede borrarlos o apagar los comentarios.
        </p>
      </Section>

      <Section id="reglas" title="Reglas de la comunidad: cero tolerancia">
        <div className={`${legal.callout} ${legal.hot}`}>
          <p>
            <strong>En SpotMyBrew no hay tolerancia para el contenido objetable ni para usuarios abusivos.</strong> Quitamos el contenido que rompa estas reglas y suspendemos o eliminamos, sin previo aviso, las cuentas de quien lo publique.
          </p>
        </div>
        <p>No se vale publicar:</p>
        <ul>
          <li>Insultos, acoso, amenazas, intimidación o ataques contra cualquier persona o grupo.</li>
          <li>Discurso de odio o discriminación por origen, raza, religión, género, orientación sexual, discapacidad o cualquier otra condición.</li>
          <li>Contenido sexual o desnudos, violencia explícita, o cualquier contenido que involucre a menores de forma inapropiada.</li>
          <li>Promoción de drogas, del consumo excesivo de alcohol, del consumo por menores o de manejar después de tomar.</li>
          <li>Spam, publicidad, enlaces engañosos, calificaciones falsas o pagadas, o calificar un lugar al que no fuiste.</li>
          <li>Mensajes masivos o no deseados, cadenas, o seguir escribiéndole a alguien que ya te pidió que pararas.</li>
          <li>Datos personales de otras personas (teléfonos, direcciones, fotos de alguien sin su permiso).</li>
          <li>Contenido ilegal o que infrinja derechos de autor, marcas o la privacidad de alguien.</li>
          <li>Suplantar a otras personas, lugares o marcas.</li>
        </ul>
        <p>
          Tampoco se vale intentar vulnerar el servicio, automatizar cuentas o descargar contenido de forma masiva, ni usar SpotMyBrew para fines ilegales.
        </p>
      </Section>

      <Section id="mensajes" title="Mensajes y stories">
        <p>
          Las mismas reglas aplican a todo lo que mandas por chat (directo o en grupo) y a tus stories, aunque no sea público:
        </p>
        <ul>
          <li>No uses los mensajes para acosar, amenazar, intimidar, mandar spam o contenido sexual a nadie, ni para vender o promover cosas ilegales.</li>
          <li>No mandes ni publiques contenido ilegal, fotos o videos de otras personas sin su permiso, ni nada que involucre a menores de forma inapropiada.</li>
          <li>En las stories y en las Destacadas de tu perfil aplican las mismas reglas que en las calificaciones, incluido no promover el consumo excesivo de alcohol ni manejar después de tomar.</li>
          <li>No uses los links de invitación para mandar spam ni para hacerte pasar por otra persona.</li>
          <li>Si agregas a alguien a un grupo, respeta su decisión si se sale.</li>
        </ul>
        <p>
          Puedes reportar un mensaje o una story y bloquear a quien te escriba. Quien bloqueas ya no puede escribirte en un chat directo. Podemos borrar mensajes, stories y Destacadas que rompan estas reglas y suspender o eliminar las cuentas que los manden. Nuestro equipo no lee los mensajes, salvo los que alguien nos reporta.
        </p>
      </Section>

      <Section id="moderacion" title="Reportes y moderación">
        <p>
          Cualquier persona con cuenta puede <strong>reportar</strong> un check-in, un comentario, un mensaje, una story o un usuario desde el menú “⋯” (o manteniendo presionado un mensaje), y <strong>bloquear</strong> a un usuario desde su perfil o desde el chat. Al bloquear a alguien dejas de ver su contenido, sus mensajes y sus avisos, no puede ver tu perfil ni escribirte, dejan de seguirse y se cancelan las solicitudes pendientes; no le avisamos. Ves y desbloqueas a quien bloqueaste en Configuración → Privacidad → Cuentas bloqueadas.
        </p>
        <p>
          <strong>Revisamos todos los reportes en menos de 24 horas.</strong> Si el contenido rompe estas reglas, lo quitamos y tomamos acción contra la cuenta que lo publicó, incluida su eliminación. También puedes reportar algo escribiendo a {mail}.
        </p>
        <p>Podemos quitar contenido o limitar cuentas cuando sea necesario para proteger a la comunidad, aunque nadie lo haya reportado.</p>
      </Section>

      <Section id="alcohol" title="Consumo responsable">
        <p>
          Las calificaciones son opiniones de la comunidad, no recomendaciones nuestras. Si tomas alcohol, hazlo con moderación y nunca manejes después de tomar. SpotMyBrew no vende alcohol ni tiene relación con los lugares que aparecen, salvo que se diga lo contrario.
        </p>
      </Section>

      <Section id="servicio" title="El servicio">
        <ul>
          <li>SpotMyBrew es gratuito y se ofrece “tal cual”. Hacemos lo posible para que funcione bien, pero puede tener fallas, cambiar o dejar de estar disponible.</li>
          <li>La información de los lugares (horarios, direcciones, si siguen abiertos) puede no estar al día. Verifícala antes de ir.</li>
          <li>En la medida que lo permita la ley, no somos responsables por daños indirectos derivados del uso del servicio ni por lo que publiquen otras personas.</li>
          <li>Los nombres y marcas de los lugares pertenecen a sus dueños.</li>
        </ul>
      </Section>

      <Section id="terminar" title="Cerrar tu cuenta">
        <p>
          Puedes borrar tu cuenta cuando quieras en <strong>Configuración → Cuenta → Eliminar mi cuenta</strong> (o <strong>Perfil → Editar</strong>). Se borran tus datos como explica el <Link href="/privacidad#derechos">Aviso de privacidad</Link>. Nosotros podemos suspender o borrar cuentas que rompan estos términos.
        </p>
      </Section>

      <Section id="ley" title="Ley aplicable, cambios y contacto">
        <p>
          Estos términos se rigen por las leyes de México. Cualquier controversia se resolverá ante los tribunales competentes de Tijuana, Baja California, salvo que la ley te dé derecho a otro fuero. Si cambiamos estos términos publicaremos la nueva versión aquí; si el cambio es importante te avisaremos en la app. Dudas: {mail}.
        </p>
      </Section>
    </LegalPage>
  );
}
