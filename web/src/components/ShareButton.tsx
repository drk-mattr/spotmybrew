"use client";

import { useState } from "react";

export default function ShareButton({ title, path, className }: { title: string; path: string; className?: string }) {
  const [copied, setCopied] = useState(false);

  async function share() {
    const url = `${window.location.origin}${path}`;
    if (navigator.share) {
      await navigator.share({ title, url }).catch(() => {});
    } else {
      await navigator.clipboard.writeText(url);
      setCopied(true);
    }
  }

  return (
    <button type="button" className={className} onClick={share}>
      {copied ? "Link copiado" : "Compartir"}
    </button>
  );
}
