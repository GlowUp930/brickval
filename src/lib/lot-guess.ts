export const LOT_GUESSES = ["Under $40", "$40 to $79", "$80 or more"] as const;

// Whole dollars at the edges of the three printed ranges.
const LOWEST = [0, 40, 80];
const HIGHEST = [40, 79, Infinity];

export function lotReply(totalCents: number, guess: number): string {
  const total = totalCents / 100;
  const answer = total < 40 ? 0 : total < 80 ? 1 : 2;
  if (guess === answer) return "You got it.";
  const gap = Math.max(1, Math.floor(guess < answer ? total - HIGHEST[guess] : LOWEST[guess] - total));
  return guess < answer ? `Worth $${gap} more than your best guess.` : `Worth $${gap} less than your lowest guess.`;
}
