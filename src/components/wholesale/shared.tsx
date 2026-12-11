import type { ReactNode } from "react";
import { X, Search, PackageOpen } from "lucide-react";
import { Button } from "@/components/ui/button";
export function Brand() {
  return (
    <div className="brand">
      <svg className="brand-mark" viewBox="0 0 40 44" fill="none" aria-hidden="true">
        <path d="M5 13 20 5l15 8v19L20 40 5 32V13Z" stroke="currentColor" strokeWidth="2.5" />
        <path d="m5 13 15 9 15-9M20 22v18M12 9l15 9v10" stroke="currentColor" strokeWidth="2.5" />
        <path d="M9 25v5l6 3v-5l-6-3Z" fill="currentColor" />
      </svg>
      <div className="brand-name">
        Wholesale
        <br />
        Manager<small>Business, in balance</small>
      </div>
    </div>
  );
}
export function Modal({
  title,
  children,
  onClose,
  wide = false,
}: {
  title: string;
  children: ReactNode;
  onClose: () => void;
  wide?: boolean;
}) {
  return (
    <div
      className="sheet-overlay"
      onMouseDown={(e) => {
        if (e.target === e.currentTarget) onClose();
      }}
    >
      <section
        className={`sheet ${wide ? "wide" : ""}`}
        role="dialog"
        aria-modal="true"
        aria-label={title}
      >
        <header className="sheet-header">
          <h2>{title}</h2>
          <Button variant="ghost" size="icon" onClick={onClose} aria-label="Close">
            <X />
          </Button>
        </header>
        {children}
      </section>
    </div>
  );
}
export function SearchBox({
  value,
  onChange,
  placeholder = "Search...",
}: {
  value: string;
  onChange: (v: string) => void;
  placeholder?: string;
}) {
  return (
    <div className="search">
      <Search />
      <input
        aria-label={placeholder}
        placeholder={placeholder}
        value={value}
        onChange={(e) => onChange(e.target.value)}
      />
    </div>
  );
}
export function Empty({
  title,
  note,
  children,
}: {
  title: string;
  note?: string;
  children?: ReactNode;
}) {
  return (
    <div className="empty">
      <PackageOpen size={30} />
      <strong>{title}</strong>
      {note && <p>{note}</p>}
      {children}
    </div>
  );
}
export function Status({ status }: { status: string }) {
  const kind = status === "PAID" ? "" : status === "CANCELLED" ? "overdue" : "due";
  return (
    <span className={`pill ${kind}`}>
      <span className="status-dot" />
      {status.charAt(0) + status.slice(1).toLowerCase()}
    </span>
  );
}
export function Field({
  label,
  name,
  value,
  onChange,
  type = "text",
  required = false,
}: {
  label: string;
  name: string;
  value: string;
  onChange: (name: string, value: string) => void;
  type?: string;
  required?: boolean;
}) {
  return (
    <label>
      {label}
      <input
        name={name}
        value={value}
        onChange={(e) => onChange(name, e.target.value)}
        type={type}
        required={required}
      />
    </label>
  );
}
