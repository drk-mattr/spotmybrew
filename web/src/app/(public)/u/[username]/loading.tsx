import { getT } from "@/i18n/server";

// Mientras carga el perfil: la misma columna (foto, nombre, números, acciones, pestañas y dos tarjetas).
export default async function Loading() {
  const t = await getT();
  return (
    <main className="profile" aria-busy="true">
      <span className="sr-only" role="status">
        {t("common.loading")}
      </span>
      <div className="wrap profile-col profile-head" aria-hidden="true">
        <div className="skel" style={{ width: 96, height: 96, borderRadius: "50%" }} />
        <div className="skel" style={{ width: 180, height: 26 }} />
        <div className="skel" style={{ width: 110, height: 14 }} />
        <div className="profile-stats">
          {[0, 1, 2, 3].map((i) => (
            <div key={i} className="profile-stat">
              <div className="skel" style={{ width: 34, height: 22 }} />
              <div className="skel" style={{ width: 64, height: 11, marginTop: 4 }} />
            </div>
          ))}
        </div>
        <div className="profile-actions">
          <div className="skel" style={{ flex: 1, height: 40, borderRadius: 20 }} />
          <div className="skel" style={{ flex: 1, height: 40, borderRadius: 20 }} />
        </div>
      </div>
      <div className="wrap profile-col profile-body" aria-hidden="true">
        <div className="profile-tabs" style={{ height: 49 }} />
        <div className="skel" style={{ height: 320, borderRadius: 28 }} />
        <div className="skel" style={{ height: 120, borderRadius: 28 }} />
      </div>
    </main>
  );
}
