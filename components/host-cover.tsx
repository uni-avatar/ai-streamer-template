"use client";

import { useState } from "react";

type HostCoverProps = {
  src: string | null;
  name: string;
};

function initials(name: string): string {
  return name
    .split(/\s+/)
    .filter(Boolean)
    .slice(0, 2)
    .map((part) => part[0]?.toUpperCase() ?? "")
    .join("");
}

/** Cover image with a deterministic gradient fallback (broken URLs are common). */
export function HostCover({ src, name }: HostCoverProps) {
  const [failed, setFailed] = useState(false);

  if (!src || failed) {
    return (
      <div className="cover cover-fallback" aria-hidden="true">
        <span>{initials(name) || "AI"}</span>
      </div>
    );
  }

  return (
    // eslint-disable-next-line @next/next/no-img-element -- arbitrary platform cover hosts
    <img
      className="cover"
      src={src}
      alt={`${name} cover`}
      loading="lazy"
      onError={() => setFailed(true)}
    />
  );
}
