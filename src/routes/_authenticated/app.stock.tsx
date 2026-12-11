import { createFileRoute } from "@tanstack/react-router";
import { LiveWorkspace } from "@/components/wholesale/workspace";
import { businessQuery } from "@/lib/wholesale/queries";
import { pageHead } from "@/lib/wholesale/metadata";
export const Route = createFileRoute("/_authenticated/app/stock")({
  head: () =>
    pageHead("Stock & products", "Manage products, prices, stock levels and reorder alerts."),
  loader: ({ context }) => context.queryClient.ensureQueryData(businessQuery()),
  component: () => <LiveWorkspace view="stock" />,
});
