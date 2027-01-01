import { toNextJsHandler } from "better-auth/next-js";
import { NextResponse } from "next/server";
import { auth } from "@/lib/auth";

const unavailable = async () => NextResponse.json({ error: "sign_in_unavailable", message: "Sign-in is temporarily unavailable. Please try again shortly." }, { status: 503 });

export const { GET, POST } = auth ? toNextJsHandler(auth) : { GET: unavailable, POST: unavailable };
