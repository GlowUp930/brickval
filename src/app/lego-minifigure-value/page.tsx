import Link from "next/link";
import { Facts, GuidePage, Steps } from "@/components/guide/GuidePage";
import { LotPrices } from "@/components/guide/LotPrices";
import { pageMetadata } from "@/lib/site";

export const metadata = pageMetadata("/lego-minifigure-value");

export default function MinifigureValuePage() {
  return (
    <GuidePage
      campaign="minifig-value"
      heading="How much is your LEGO minifigure worth?"
      intro="Look at what buyers paid for the same figure, not at what sellers are asking."
      example={<LotPrices />}
      firstSection={(
        <Steps
          heading="How to check a minifigure’s value"
          steps={[
            <>Find the exact version. One character can come in many, each with its own price. You can <Link href="/lego-minifigure-scanner" className="underline underline-offset-4">identify it from a photo</Link> or compare the prints.</>,
            "Look at completed sales. Anyone can ask any price, but a sale shows what someone paid.",
            "Compare like with like: new with new, used with used, over months instead of one lucky sale.",
          ]}
        />
      )}
      questions={[
        { question: "Are LEGO minifigures worth money?", answer: "Many are. The six above are ordinary used figures, and the list shows what similar ones sell for." },
        { question: "Where do the prices come from?", answer: "From completed BrickLink sales over the past 6 months, averaged. If a figure has no recent sales, BrickValue shows the average asking price and says so." },
        { question: "Can I price a whole lot at once?", answer: "Yes. Photograph up to 60 figures together. BrickValue prices each one and adds up the total." },
      ]}
    >
      <Facts
        heading="Why two versions of one character have different prices"
        intro="Two of the figures above are Batman, and they don’t sell for the same price. These are the usual reasons."
        facts={[
          { name: "Version", text: "A different print, cape or cowl makes it a different figure to collectors." },
          { name: "Condition", text: "Cracks in the torso or arms, faded prints and loose joints all lower the price." },
          { name: "Missing parts", text: "A lost cape, helmet or weapon counts. So does a swapped one." },
          { name: "Demand", text: "Prices can move when a film comes out or a set retires." },
        ]}
      />
    </GuidePage>
  );
}
