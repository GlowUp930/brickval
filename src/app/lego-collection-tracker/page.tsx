import Link from "next/link";
import { Facts, GuidePage, Note } from "@/components/guide/GuidePage";
import { LotPrices } from "@/components/guide/LotPrices";
import { pageMetadata } from "@/lib/site";

export const metadata = pageMetadata("/lego-collection-tracker");

export default function CollectionTrackerPage() {
  return (
    <GuidePage
      campaign="collection"
      heading="Track your LEGO collection and its value"
      intro="Save minifigures and sets on your iPhone, then see what they’re worth together."
      example={<LotPrices collection />}
      firstSection={(
        <Facts
          heading="Build your list quickly"
          intro="You don’t have to type in every name."
          facts={[
            { name: "Minifigures", text: <><Link href="/lego-minifigure-scanner" className="underline underline-offset-4">Photograph up to 60 at once</Link>, check the matches and save them together.</> },
            { name: "Sets", text: <>Enter the <Link href="/lego-set-value" className="underline underline-offset-4">set number</Link> from the box or the instructions.</> },
            { name: "Condition", text: "Mark each item new or used, because the two sell for different prices." },
            { name: "Prices", text: "They refresh once a day when you open your collection." },
          ]}
        />
      )}
      questions={[
        { question: "How do I keep track of a LEGO collection?", answer: "List each set and figure with its condition. A spreadsheet works for a short list. BrickValue builds the list from photos and set numbers, and updates the prices for you." },
        { question: "What is my LEGO collection worth?", answer: "Add up what each item recently sold for in the same condition as yours. That is the total BrickValue shows. Selling everything at once usually brings in less." },
        { question: "Does it sync between devices?", answer: "No. Your collection is saved on your iPhone, and you can export a copy from your profile." },
      ]}
    >
      <Note heading="One chart for everything you own">
        BrickValue adds up the average price of every item and draws the total over the past month, 3 months or 6 months.
      </Note>
    </GuidePage>
  );
}
