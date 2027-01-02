import Link from "next/link";
import { FigurePhoto } from "@/components/guide/FigurePhoto";
import { Facts, GuidePage, Note, Steps } from "@/components/guide/GuidePage";
import { LOT_FIGURES } from "@/lib/lot-figures";
import { pageMetadata } from "@/lib/site";

export const metadata = pageMetadata("/lego-minifigure-scanner");

export default function MinifigureScannerPage() {
  return (
    <GuidePage
      campaign="minifig-scanner"
      heading="Identify a LEGO minifigure from a photo"
      intro="Point your iPhone at a loose minifigure. BrickValue finds its name, its number and what it sells for."
      example={(
        <figure>
          <ul className="grid grid-cols-3 gap-x-3 gap-y-6 sm:gap-x-4 sm:gap-y-7">
            {LOT_FIGURES.map(({ id, name }, index) => (
              <li key={id}>
                <FigurePhoto index={index} alt={`${name} LEGO minifigure`} className="rounded-2xl" />
                <p className="mt-3 text-[15px] leading-5 font-extrabold sm:text-lg sm:leading-6">{name}</p>
                <p className="text-sm text-[var(--muted-strong)]">{id}</p>
              </li>
            ))}
          </ul>
          <figcaption className="mt-6 text-sm leading-6 text-[var(--muted-strong)]">Six loose figures and their closest catalog match. Some accessories were swapped.</figcaption>
        </figure>
      )}
      firstSection={(
        <Steps
          heading="How to scan a LEGO minifigure"
          steps={[
            "Put the figure on a plain surface in even light, facing the camera.",
            "Open BrickValue and point your iPhone at it. The photo is taken for you once the figure is steady.",
            "Check the match. If BrickValue isn’t sure, it shows the closest figures and you choose.",
          ]}
        />
      )}
      questions={[
        { question: "Is there an app that identifies LEGO minifigures?", answer: "Yes. BrickValue does it on iPhone. It matches your photo to a catalog of known figures, then shows the name, the number and recent prices." },
        { question: "Can I scan several minifigures at once?", answer: "Yes. One photo can hold up to 60. You check the matches, then save them all together." },
        { question: "Can I scan LEGO sets too?", answer: <>Sets are looked up by number instead. Use the number on the box to <Link href="/lego-set-value" className="underline underline-offset-4">check a set’s value</Link>.</>, answerText: "Sets are looked up by number instead. Use the number on the box to check a set’s value." },
      ]}
    >
      <Note heading="Still in a sealed box or blind bag?">
        BrickValue reads the figure, not the code on the box, so it can’t tell you who is inside. Once it’s open, scan the figure to see what it sells for. Read <Link href="/blog/scan-lego-blind-bags" className="underline underline-offset-4">scanning LEGO blind bags and boxes</Link>.
      </Note>
      <Facts
        heading="How to identify a minifigure by hand"
        intro="There is no catalog number printed on a minifigure. Check these four parts, then compare them with a catalog such as BrickLink’s or Brickset’s."
        facts={[
          { name: "Torso", text: "Start with the print on the front, then turn the figure around. It points to the character, and often to the theme." },
          { name: "Face", text: "Lift the hair or helmet. Many heads have a second face on the other side." },
          { name: "Legs", text: "Are they printed or plain, and which color? Two versions can differ only here." },
          { name: "Hair, helmet and cape", text: "These separate versions of one character. They are also easily swapped or lost." },
        ]}
      />
    </GuidePage>
  );
}
