import { createFileRoute } from "@tanstack/react-router";
import { LiveWorkspace } from "@/components/wholesale/workspace";
import { businessQuery } from "@/lib/wholesale/queries";
import { pageHead } from "@/lib/wholesale/metadata";
export const Route = createFileRoute("/_authenticated/app/purchases")({
  head: () => pageHead("Purchases", "Track supplier invoices and incoming inventory."),
  loader: ({ context }) => context.queryClient.ensureQueryData(businessQuery()),
  component: () => <LiveWorkspace view="purchases" />,
});
