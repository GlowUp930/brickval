import Link from "next/link";
import { Facts, GuidePage, Note } from "@/components/guide/GuidePage";
import { SetHistory } from "@/components/home/SetHistory";
import { pageMetadata } from "@/lib/site";

export const metadata = pageMetadata("/lego-set-value");

export default function SetValuePage() {
  return (
    <GuidePage
      campaign="set-value"
      heading="Check your LEGO set’s value by number"
      intro="Type the number from the box. See what buyers paid, new or used."
      example={<SetHistory />}
      firstSection={(
        <Facts
          heading="Where to find the set number"
          intro="It’s a short number, like 10307 for the Eiffel Tower."
          facts={[
            { name: "On the box", text: "Look near the age and the piece count." },
            { name: "On the instructions", text: "It’s on the front cover, just below the LEGO logo." },
            { name: "Bought online", text: "The product page shows it, and old order emails often do too." },
            { name: "No box or booklet", text: "Search a set catalog such as Brickset by theme and year, then match the picture." },
          ]}
        />
      )}
      questions={[
        { question: "How do I find out what my LEGO set is worth?", answer: "Find the set number, then look at completed sales in the same condition. Enter the number in BrickValue to see the average, the lowest, the highest and how many sold." },
        { question: "Are retired sets worth more?", answer: "Often, but not always. Check what the set sold for in recent months instead of going by its age." },
        { question: "Can I scan the box instead?", answer: <>Not in the iPhone app. Sets are looked up by number, and scanning is for <Link href="/lego-minifigure-scanner" className="underline underline-offset-4">minifigures</Link>.</>, answerText: "Not in the iPhone app. Sets are looked up by number, and scanning is for minifigures." },
      ]}
    >
      <Note heading="New, used or missing pieces?">
        Choose New only if the set is still sealed. Used sets usually sell for less, and missing pieces, minifigures or instructions lower the price again. For the wider picture, see <Link href="/lego-value" className="underline underline-offset-4">how LEGO is valued</Link>.
      </Note>
    </GuidePage>
  );
}
