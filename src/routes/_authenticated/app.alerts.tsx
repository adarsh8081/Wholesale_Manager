import { createFileRoute } from "@tanstack/react-router";
import { LiveWorkspace } from "@/components/wholesale/workspace";
import { businessQuery } from "@/lib/wholesale/queries";
import { pageHead } from "@/lib/wholesale/metadata";
export const Route = createFileRoute("/_authenticated/app/alerts")({
  head: () => pageHead("Alerts", "Follow up overdue customer payments and low stock."),
  loader: ({ context }) => context.queryClient.ensureQueryData(businessQuery()),
  component: () => <LiveWorkspace view="alerts" />,
});
