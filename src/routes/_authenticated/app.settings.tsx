import { createFileRoute } from "@tanstack/react-router";
import { LiveWorkspace } from "@/components/wholesale/workspace";
import { businessQuery } from "@/lib/wholesale/queries";
import { pageHead } from "@/lib/wholesale/metadata";
export const Route = createFileRoute("/_authenticated/app/settings")({
  head: () =>
    pageHead("Settings & backup", "Business details, billing preferences and backup exports."),
  loader: ({ context }) => context.queryClient.ensureQueryData(businessQuery()),
  component: () => <LiveWorkspace view="settings" />,
});
