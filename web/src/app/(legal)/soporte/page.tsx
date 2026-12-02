import type { Metadata } from "next";
import Link from "next/link";
import LegalPage, { Section, legal } from "@/components/LegalPage";
import { LEGAL } from "@/lib/copy";

export const metadata: Metadata = {
  title: "Soporte",
  description: "Ayuda con SpotMyBrew: cómo entrar, calificar, agregar un lugar, reportar contenido y borrar tu cuenta.",
  alternates: { canonical: "/soporte" },
};

const FAQ: { q: string; a: React.ReactNode }[] = [
  {
    q: "¿Cómo entro? No tengo contraseña.",
    a: (
      <>
        <p>SpotMyBrew no usa contraseñas. Toca <strong>Entrar</strong>, escribe tu correo y te mandamos un código de 6 dígitos. Escríbelo en la app (o abre el link del correo) y listo. Si es tu primera vez, eliges tu @usuario.</p>
        <p>¿No llega? Revisa spam o promociones, espera un minuto y pide otro. El código vence en 10 minutos.</p>
      </>
    ),
  },
  {
    q: "¿Cómo califico un lugar?",
    a: <p>Toca <strong>Calificar</strong>, elige dónde estás (o búscalo), di qué tomaste, ponle de media a cinco estrellas y, si quieres, una nota y una foto. Puedes calificar varias bebidas en el mismo lugar.</p>,
  },
  {
    q: "¿Cómo agrego un lugar que no aparece?",
    a: <p>En el paso “¿Dónde estás?” toca <strong>Agregar lugar</strong>, escribe el nombre y si es café o cervecería. Tienes que estar ahí: pedimos tu ubicación y el lugar debe quedar a menos de 300 m de ti, para evitar lugares falsos.</p>,
  },
  {
    q: "¿Cómo reporto un check-in o a un usuario?",
    a: (
      <>
        <p>En cualquier check-in toca <strong>⋯ → Reportar</strong>. En el perfil de alguien toca <strong>⋯ → Reportar usuario</strong>. Elige el motivo y, si quieres, agrega detalles. Revisamos todos los reportes en menos de 24 horas.</p>
        <p>También puedes escribirnos a {LEGAL.email} con el link del check-in o perfil.</p>
      </>
    ),
  },
  {
    q: "¿Cómo bloqueo a alguien?",
    a: <p>En su perfil toca <strong>⋯ → Bloquear</strong>. Dejas de ver sus check-ins y avisos, y dejan de seguirse. No le avisamos. Para desbloquear, vuelve a su perfil y toca <strong>⋯ → Desbloquear</strong>.</p>,
  },
  {
    q: "¿Cómo cambio mi @usuario o cierro sesión?",
    a: <p>En <strong>Perfil → Editar</strong>.</p>,
  },
  {
    q: "¿Cómo borro un check-in?",
    a: <p>Abre tu check-in en tu perfil y bórralo. Se borra con su foto y el promedio del lugar se recalcula.</p>,
  },
  {
    q: "¿Cómo elimino mi cuenta?",
    a: (
      <>
        <p>En <strong>Perfil → Editar → Eliminar mi cuenta</strong> y escribe ELIMINAR para confirmar. Se borra al instante tu perfil, correo, calificaciones, fotos, follows y avisos. No se puede deshacer.</p>
        <p>Si ya no tienes acceso, escríbenos desde el correo de tu cuenta a {LEGAL.email} con el asunto “Eliminar mi cuenta”.</p>
      </>
    ),
  },
  {
    q: "¿Quién puede usar SpotMyBrew?",
    a: <p>Mayores de 18 años, porque también calificamos lugares donde se sirve alcohol. Más detalles en los <Link href="/terminos">Términos</Link>.</p>,
  },
];

export default function SoportePage() {
  return (
    <LegalPage
      eyebrow="SOPORTE"
      title="¿En qué te ayudamos?"
      lead={
        <>
          Escríbenos a <a href={`mailto:${LEGAL.email}`}>{LEGAL.email}</a> y te contestamos en menos de 2 días hábiles. Los reportes de contenido los revisamos en menos de 24 horas.
        </>
      }
    >
      <div className={legal.cards}>
        <a className={legal.card} href={`mailto:${LEGAL.email}?subject=Ayuda%20con%20SpotMyBrew`}>
          <b>Escríbenos</b>
          <span>{LEGAL.email}</span>
        </a>
        <Link className={legal.card} href="/privacidad">
          <b>Privacidad</b>
          <span>Qué datos usamos y cómo borrarlos.</span>
        </Link>
        <Link className={legal.card} href="/terminos">
          <b>Términos</b>
          <span>Reglas de la comunidad y moderación.</span>
        </Link>
      </div>

      <Section id="preguntas" title="Preguntas frecuentes">
        <div className={legal.faq}>
          {FAQ.map((item, i) => (
            <details key={item.q} open={i === 0}>
              <summary>{item.q}</summary>
              <div className={legal.answer}>{item.a}</div>
            </details>
          ))}
        </div>
      </Section>
    </LegalPage>
  );
}
