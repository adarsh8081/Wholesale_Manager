import { useState } from "react";
import { useServerFn } from "@tanstack/react-start";
import { useQueryClient } from "@tanstack/react-query";
import { Save } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { saveProfile } from "@/lib/wholesale/data.functions";
import { profileSchema, initials, type AccountProfile } from "@/lib/wholesale/profile";
export function ProfileAvatar({ profile }: { profile?: AccountProfile | null | undefined }) {
  const [failed, setFailed] = useState(false);
  return (
    <div className="avatar overflow-hidden" title={profile?.display_name || "Your account"}>
      {profile?.avatar_url && !failed ? (
        <img
          src={profile.avatar_url}
          className="h-full w-full object-cover"
          alt=""
          referrerPolicy="no-referrer"
          onError={() => setFailed(true)}
        />
      ) : (
        initials(profile?.display_name || "")
      )}
    </div>
  );
}
export function ProfileSettings({ profile }: { profile?: AccountProfile | null | undefined }) {
  const [name, setName] = useState(profile?.display_name || "");
  const [avatar, setAvatar] = useState(profile?.avatar_url || "");
  const [busy, setBusy] = useState(false);
  const save = useServerFn(saveProfile);
  const query = useQueryClient();
  return (
    <section className="form-section">
      <h2>Personal profile</h2>
      <div className="flex items-center gap-3 mb-5">
        <ProfileAvatar key={profile?.avatar_url} profile={profile} />
        <strong>{profile?.display_name || "Your account"}</strong>
      </div>
      <form
        onSubmit={async (e) => {
          e.preventDefault();
          setBusy(true);
          try {
            const data = profileSchema.parse({ display_name: name, avatar_url: avatar.trim() });
            await save({ data });
            await query.invalidateQueries({ queryKey: ["business"] });
            toast.success("Profile saved");
          } catch (e) {
            toast.error(e instanceof Error ? e.message : "Could not save profile");
          } finally {
            setBusy(false);
          }
        }}
      >
        <div className="form-grid">
          <label>
            Display name
            <input
              value={name}
              onChange={(e) => setName(e.target.value)}
              maxLength={100}
              autoComplete="name"
            />
          </label>
          <label>
            Avatar image URL
            <input
              type="url"
              value={avatar}
              onChange={(e) => setAvatar(e.target.value)}
              placeholder="https://"
            />
          </label>
        </div>
        <Button className="mt-5" type="submit" disabled={busy}>
          <Save />
          {busy ? "Saving..." : "Save profile"}
        </Button>
      </form>
    </section>
  );
}
