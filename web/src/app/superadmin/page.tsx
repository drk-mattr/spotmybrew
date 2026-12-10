import Link from "next/link";
import { notFound } from "next/navigation";
import { getT } from "@/i18n/server";
import { publicApi } from "@/lib/api";
import type { SuperOverview } from "@/lib/types";
import { getViewer } from "@/lib/viewer";
import Overview, { DAYS } from "@/components/superadmin/Overview";
import TableView from "@/components/superadmin/TableView";
import Links, { type SuperLinks } from "@/components/superadmin/Links";
import { isTable, label, TABLES } from "@/components/superadmin/data";
import admin from "@/components/admin/Admin.module.css";

// Resumen (?tab=overview, ?days=7|30|90), links cortos (?tab=links) o una tabla (?tab=users, ?tab=checkins…).
export default async function SuperadminPage({ searchParams }: { searchParams: Promise<{ tab?: string; days?: string }> }) {
  if (!(await getViewer())?.superadmin) notFound();
  const t = await getT();
  const { tab: rawTab, days: rawDays } = await searchParams;
  const tab = isTable(rawTab) || rawTab === "links" ? rawTab : "overview";
  const days = DAYS.includes(Number(rawDays)) ? Number(rawDays) : 30;
  const overview = tab === "overview" ? await publicApi<SuperOverview>(`/v1/superadmin/overview?days=${days}`) : null;
  const links = tab === "links" ? await publicApi<SuperLinks>(`/v1/superadmin/links?days=${days}`) : null;

  return (
    <>
      <nav className={admin.tabs} aria-label={t("superadmin.title")}>
        <Link href="/superadmin" aria-current={tab === "overview" ? "page" : undefined}>
          {t("superadmin.overview")}
        </Link>
        <Link href="/superadmin?tab=links" aria-current={tab === "links" ? "page" : undefined}>
          {t("superadmin.links")}
        </Link>
        {TABLES.map((name) => (
          <Link key={name} href={`/superadmin?tab=${name}`} aria-current={tab === name ? "page" : undefined}>
            {label(t, "tables", name)}
          </Link>
        ))}
      </nav>
      {tab === "overview" ? <Overview data={overview} days={days} /> : tab === "links" ? <Links data={links} days={days} /> : <TableView key={tab} table={tab} />}
    </>
  );
}
