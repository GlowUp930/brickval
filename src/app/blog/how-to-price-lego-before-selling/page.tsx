import Link from "next/link";
import { Facts, GuidePage, Note, Steps } from "@/components/guide/GuidePage";
import { LotPrices } from "@/components/guide/LotPrices";
import { articleStructuredData, pageMetadata } from "@/lib/site";

export const metadata = pageMetadata("/blog/how-to-price-lego-before-selling");

export default function PriceBeforeSellingPage() {
  return (
    <GuidePage
      campaign="price-sell"
      extraJsonLd={[articleStructuredData("/blog/how-to-price-lego-before-selling")]}
      heading="How to price LEGO before selling"
      intro="Price from completed sales and the condition of what you have. Then decide whether you are selling items one by one or as a lot."
      example={<LotPrices />}
      firstSection={(
        <Steps
          heading="A practical pricing order"
          steps={[
            "Sort sets, minifigures, and loose bricks. Price the identifiable items first.",
            "For each set, find the number. For each figure, identify the exact version.",
            "Check completed sales in the same condition, then choose an asking price you can live with.",
          ]}
        />
      )}
      questions={[
        { question: "Where can I sell LEGO?", answer: "People sell on marketplaces such as BrickLink, eBay, and local sale groups, and some shops buy collections. Compare the likely sale price with fees, postage, and the time each route takes." },
        { question: "Should I sell a collection as one lot?", answer: "A single lot is faster. Selling sets and figures separately usually takes longer and can bring in more, because each item is priced on its own." },
        { question: "Should I use the highest sale I can find?", answer: "No. One high sale can be unusual. Use recent completed sales in the same condition, and look at the average." },
        { question: "How can BrickValue help?", answer: <>Scan minifigures, look up set numbers, and keep a <Link href="/lego-collection-tracker" className="underline underline-offset-4">collection list</Link> with estimated values. The prices are estimates from marketplace sales, not a promise of what a buyer will pay.</>, answerText: "Scan minifigures, look up set numbers, and keep a collection list with estimated values. The prices are estimates from marketplace sales, not a promise of what a buyer will pay." },
      ]}
    >
      <Facts
        heading="What to write down before you list anything"
        intro="A buyer needs enough detail to compare your item with recent sales."
        facts={[
          { name: "Identity", text: "Set number, or the minifigure name and catalog number once you know it." },
          { name: "Condition", text: "Sealed, complete used, or used with wear. Say if the box or instructions are missing." },
          { name: "Completeness", text: "List missing figures, accessories, or key pieces. Do not describe a partial set as complete." },
          { name: "Sold price range", text: "Note the recent average, and the low and high sales if you have them. That range is more useful than one number." },
        ]}
      />
      <Note heading="Completed sales first">
        Asking prices show what sellers want. Completed sales show what buyers paid. BrickValue uses completed BrickLink sales first, and labels an asking price when there are no recent sales. Read more on the <Link href="/lego-value" className="underline underline-offset-4">LEGO value</Link> page.
      </Note>
      <Steps
        heading="Lot or separate items"
        steps={[
          "If you need the space quickly, a lot price based on the identified items is a starting point. Expect a lot to sell for less than the sum of careful individual sales.",
          "If you can wait, list the sets and figures that have clear recent sales on their own.",
          "Keep common loose bricks together unless you already sell parts. They take time to sort and usually add less than the sets and figures.",
          <>Check each set on the <Link href="/lego-set-value" className="underline underline-offset-4">set value</Link> page, and each figure with the <Link href="/lego-minifigure-scanner" className="underline underline-offset-4">minifigure scanner</Link>.</>,
        ]}
      />
      <Facts
        heading="Marketplaces, stated plainly"
        intro="This is not a ranking. Each route has a different amount of work."
        facts={[
          { name: "BrickLink", text: "A marketplace built around LEGO sets, minifigures, and parts. Buyers there often search by catalog number." },
          { name: "eBay", text: "A general marketplace. Completed sales can be useful, and listings compete with many other sellers." },
          { name: "Local sale", text: "A local buyer can collect in person. The price is whatever you both agree." },
          { name: "Shops that buy collections", text: "Some shops buy LEGO outright. A shop offer is often lower than selling items yourself, in exchange for a faster sale." },
        ]}
      />
    </GuidePage>
  );
}
