import { useState } from "react";
import { Link, useNavigate } from "@tanstack/react-router";
import { useQueryClient, useSuspenseQuery } from "@tanstack/react-query";
import {
  LayoutDashboard,
  Receipt,
  Users,
  Package,
  ShoppingBag,
  Truck,
  ChartNoAxesCombined,
  Bell,
  Settings as SettingsIcon,
  ChevronRight,
  Menu,
  LogOut,
  ChevronDown,
  X,
} from "lucide-react";
import { Button } from "@/components/ui/button";
import { supabase } from "@/integrations/supabase/client";
import { businessQuery } from "@/lib/wholesale/queries";
import { sampleState } from "@/lib/wholesale/sample-state";
import { BusinessProvider } from "./context";
import { Brand } from "./shared";
import { ProfileAvatar } from "./profile";
import { Dashboard, Reports, Alerts, Purchases, Settings } from "./views";
import { Stock, Customers, Suppliers } from "./masters";
import { NewBill, Bills } from "./billing";
import type { BusinessState } from "@/lib/wholesale/domain";
export type View =
  | "dashboard"
  | "bills"
  | "new-bill"
  | "stock"
  | "customers"
  | "suppliers"
  | "purchases"
  | "new-purchase"
  | "reports"
  | "alerts"
  | "settings";
const navigation = [
  { view: "dashboard", label: "Overview", icon: LayoutDashboard, demo: "/", live: "/dashboard" },
  { view: "bills", label: "Bills", icon: Receipt, demo: "/bills", live: "/app/bills" },
  {
    view: "customers",
    label: "Customers",
    icon: Users,
    demo: "/customers",
    live: "/app/customers",
  },
  { view: "stock", label: "Stock & products", icon: Package, demo: "/stock", live: "/app/stock" },
  {
    view: "purchases",
    label: "Purchases",
    icon: ShoppingBag,
    demo: "/purchases",
    live: "/app/purchases",
  },
  {
    view: "suppliers",
    label: "Suppliers",
    icon: Truck,
    demo: "/suppliers",
    live: "/app/suppliers",
  },
  {
    view: "reports",
    label: "Reports",
    icon: ChartNoAxesCombined,
    demo: "/reports",
    live: "/app/reports",
  },
  { view: "alerts", label: "Alerts", icon: Bell, demo: "/alerts", live: "/app/alerts" },
  {
    view: "settings",
    label: "Settings & backup",
    icon: SettingsIcon,
    demo: "/settings",
    live: "/app/settings",
  },
] as const;
export function LiveWorkspace({ view }: { view: View }) {
  const { data } = useSuspenseQuery(businessQuery());
  return <Workspace view={view} s={data} live />;
}
export function DemoWorkspace({ view }: { view: View }) {
  return <Workspace view={view} s={sampleState} live={false} />;
}
function Workspace({ view, s, live }: { view: View; s: BusinessState; live: boolean }) {
  const [open, setOpen] = useState(false);
  const nav = useNavigate();
  const query = useQueryClient();
  const title =
    view === "new-bill"
      ? "New bill"
      : view === "new-purchase"
        ? "New purchase"
        : navigation.find((n) => n.view === view)?.label || "Overview";
  const logout = async () => {
    await query.cancelQueries();
    query.clear();
    await supabase.auth.signOut();
    await nav({ to: "/auth", replace: true });
  };
  return (
    <BusinessProvider s={s} live={live}>
      <div className="workspace">
        <aside className={`sidebar ${open ? "open" : ""}`}>
          <div className="flex justify-between">
            <Brand />
            {open && (
              <Button
                variant="ghost"
                size="icon"
                onClick={() => setOpen(false)}
                aria-label="Close navigation"
              >
                <X />
              </Button>
            )}
          </div>
          <nav aria-label="Main navigation">
            <div className="nav-caption">Workspace</div>
            {navigation.slice(0, 4).map((n) => (
              <Link
                key={n.view}
                to={live ? n.live : n.demo}
                className={`nav-link ${view === n.view ? "active" : ""}`}
                onClick={() => setOpen(false)}
              >
                <n.icon />
                {n.label}
              </Link>
            ))}
            <div className="nav-caption">Manage business</div>
            {navigation.slice(4, 7).map((n) => (
              <Link
                key={n.view}
                to={live ? n.live : n.demo}
                className={`nav-link ${view === n.view ? "active" : ""}`}
                onClick={() => setOpen(false)}
              >
                <n.icon />
                {n.label}
              </Link>
            ))}
            <div className="nav-caption">Tools</div>
            {navigation.slice(7).map((n) => (
              <Link
                key={n.view}
                to={live ? n.live : n.demo}
                className={`nav-link ${view === n.view ? "active" : ""}`}
                onClick={() => setOpen(false)}
              >
                <n.icon />
                {n.label}
                {n.view === "alerts" && (
                  <span className="ml-auto pill due">
                    {s.products.filter((p) => p.stock_milli <= p.reorder_level_milli).length +
                      s.customers.filter((c) => c.opening_balance_paise > 0).length}
                  </span>
                )}
              </Link>
            ))}
          </nav>
          <footer className="sidebar-foot">
            <div className="business-chip">
              <div className="avatar">WM</div>
              <div className="identity">
                <strong>{s.settings.business_name}</strong>
                <small>{live ? "Your business workspace" : "Sample business"}</small>
              </div>
            </div>
            {live ? (
              <Button
                variant="ghost"
                className="w-full justify-start text-muted-foreground"
                onClick={() => void logout()}
              >
                <LogOut />
                Sign out
              </Button>
            ) : (
              <Button variant="outline" className="w-full" asChild>
                <Link to="/auth">
                  Open my business
                  <ChevronRight />
                </Link>
              </Button>
            )}
          </footer>
        </aside>
        <main className="app-main">
          <header className="topbar">
            <div className="breadcrumb">
              <Button
                variant="ghost"
                size="icon"
                className="menu-toggle"
                onClick={() => setOpen(!open)}
                aria-label="Open navigation"
              >
                <Menu />
              </Button>
              <LayoutDashboard size={14} />
              <span>Workspace</span>
              <ChevronRight size={12} />
              <span>{title}</span>
            </div>
            <div className="topbar-actions">
              <span className="sync-label text-xs text-muted-foreground">
                <span className="status-dot" />
                {live ? "Cloud connected" : "Sample data"}
              </span>
              {!live && <span className="demo-badge">DEMO</span>}
              <Button variant="ghost" size="icon" asChild>
                <Link to={live ? "/app/alerts" : "/alerts"} aria-label="View alerts">
                  <Bell size={18} />
                </Link>
              </Button>
              {live ? (
                <Link to="/app/settings" aria-label="Edit personal profile">
                  <ProfileAvatar key={s.profile?.avatar_url} profile={s.profile} />
                </Link>
              ) : (
                <div className="avatar">A</div>
              )}
            </div>
          </header>
          <div className="content">
            {view === "dashboard" ? (
              <Dashboard />
            ) : view === "bills" ? (
              <Bills />
            ) : view === "new-bill" ? (
              <NewBill />
            ) : view === "stock" ? (
              <Stock />
            ) : view === "customers" ? (
              <Customers />
            ) : view === "suppliers" ? (
              <Suppliers />
            ) : view === "purchases" ? (
              <Purchases />
            ) : view === "new-purchase" ? (
              <NewBill purchase />
            ) : view === "reports" ? (
              <Reports />
            ) : view === "alerts" ? (
              <Alerts />
            ) : (
              <Settings />
            )}
          </div>
        </main>
        <nav className="mobile-nav" aria-label="Mobile navigation">
          {navigation
            .filter((n) => ["dashboard", "bills", "customers", "stock"].includes(n.view))
            .map((n) => (
              <Link
                key={n.view}
                to={live ? n.live : n.demo}
                className={n.view === view ? "active" : ""}
              >
                <n.icon />
                {n.view === "stock" ? "Stock" : n.label}
              </Link>
            ))}
          <Link
            to={live ? "/app/new-bill" : "/new-bill"}
            className={view === "new-bill" ? "active" : ""}
          >
            <Receipt />
            New bill
          </Link>
        </nav>
      </div>
    </BusinessProvider>
  );
}
