"use server";

import { currentUser } from "@clerk/nextjs/server";
import { redirect } from "next/navigation";
import { getAppUrl } from "@/lib/app-url";
import { signedInUserID } from "@/lib/signed-in-user";
import { stripe } from "@/lib/stripe";

// Legacy web checkout configuration. The current BrickValue Pro offer is
// managed by Apple subscriptions in the native iOS app.
const STRIPE_PRICE_ID = process.env.STRIPE_PRICE_ID ?? "";

export async function createCheckoutSession() {
  const userId = await signedInUserID();
  if (!userId) redirect("/account");

  if (!STRIPE_PRICE_ID) {
    throw new Error(
      "The current BrickValue Pro offer is managed in the iOS app."
    );
  }

  const user = await currentUser();
  const email = user?.emailAddresses?.[0]?.emailAddress;

  const appUrl = await getAppUrl();

  const session = await stripe.checkout.sessions.create({
    mode: "payment",
    payment_method_types: ["card"],
    ...(email ? { customer_email: email } : {}),
    // clerk_user_id in session metadata so webhook can resolve the BrickValue user
    // on checkout.session.completed.
    metadata: {
      clerk_user_id: userId,
    },
    line_items: [
      {
        price: STRIPE_PRICE_ID,
        quantity: 1,
      },
    ],
    success_url: `${appUrl}/scan?upgraded=true`,
    cancel_url: `${appUrl}/upgrade`,
  });

  redirect(session.url!);
}
