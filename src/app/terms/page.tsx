import type { Metadata } from "next";
import Link from "next/link";
import { Logo } from "@/components/Logo";
import { pageMetadata } from "@/lib/site";

export const metadata: Metadata = pageMetadata({
  title: "Terms | BrickValue",
  description:
    "Read the BrickValue terms for LEGO set identification, USD market value estimates, purchases, subscriptions, account deletion, and LEGO trademark disclaimers.",
  path: "/terms",
});

export default function TermsPage() {
  return (
    <main
      className="min-h-screen px-6 py-16 max-w-2xl mx-auto"
      style={{ background: "var(--background)", color: "var(--foreground)" }}
    >
      <div className="mb-10">
        <Link href="/">
          <Logo size="sm" />
        </Link>
      </div>

      <h1 className="text-3xl font-black mb-8" style={{ color: "var(--foreground)" }}>
        Terms of Use
      </h1>
      <p className="text-sm mb-6" style={{ color: "var(--muted)" }}>
        Last updated: December 29, 2026
      </p>

      <div className="flex flex-col gap-6 text-sm leading-relaxed" style={{ color: "var(--muted)" }}>
        <section>
          <h2 className="text-lg font-bold mb-2" style={{ color: "var(--foreground)" }}>
            What BrickValue Does
          </h2>
          <p>
            BrickValue helps identify LEGO sets, minifigures, and parts from photos and shows estimated USD market values from third-party marketplace data. Prices are estimates, not guaranteed sale prices or formal appraisals.
          </p>
        </section>

        <section>
          <h2 className="text-lg font-bold mb-2" style={{ color: "var(--foreground)" }}>
            Purchases and Subscriptions
          </h2>
          <p>
            BrickValue Pro unlocks paid app features such as increased scan access. Purchases made in the iOS app are processed by Apple through the App Store. You can manage or cancel Apple subscriptions in your Apple ID account settings.
          </p>
          <p className="mt-3">
            Apple&apos;s standard end user license agreement applies to the iOS app unless Apple requires different terms. You can read it at{" "}
            <a className="underline" href="https://www.apple.com/legal/internet-services/itunes/dev/stdeula/" style={{ color: "var(--foreground)" }}>
              Apple&apos;s Standard EULA
            </a>.
          </p>
        </section>

        <section>
          <h2 className="text-lg font-bold mb-2" style={{ color: "var(--foreground)" }}>
            Accounts and Deletion
          </h2>
          <p>
            You can delete your BrickValue account from the app or from the{" "}
            <Link href="/delete-account" className="underline" style={{ color: "var(--foreground)" }}>
              Delete Account
            </Link>{" "}
            page. Deleting your account does not automatically cancel an active App Store subscription; manage that separately through Apple.
          </p>
        </section>

        <section>
          <h2 className="text-lg font-bold mb-2" style={{ color: "var(--foreground)" }}>
            LEGO Disclaimer
          </h2>
          <p>
            BrickValue is an independent app and is not sponsored, authorized, or endorsed by the LEGO Group. LEGO and related marks belong to their respective owners.
          </p>
        </section>

        <section>
          <h2 className="text-lg font-bold mb-2" style={{ color: "var(--foreground)" }}>
            BrickLink Data
          </h2>
          <p>
            The term &apos;BrickLink&apos; is a trademark of the LEGO Group BrickLink. This application uses the BrickLink API but is not endorsed or certified by LEGO BrickLink, Inc.
          </p>
        </section>

        <section>
          <h2 className="text-lg font-bold mb-2" style={{ color: "var(--foreground)" }}>
            Contact
          </h2>
          <p>
            For support or terms questions, email HelloBrickval@outlook.com.
          </p>
        </section>
      </div>
    </main>
  );
}
