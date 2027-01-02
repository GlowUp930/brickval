import Link from "next/link";
import { Facts, GuidePage, Note, Steps } from "@/components/guide/GuidePage";
import { FigurePhoto } from "@/components/guide/FigurePhoto";
import { LOT_FIGURES } from "@/lib/lot-figures";
import { articleStructuredData, pageMetadata } from "@/lib/site";

export const metadata = pageMetadata("/blog/scan-lego-blind-bags");

export default function BlindBagGuidePage() {
  return (
    <GuidePage
      campaign="blind-bags"
      extraJsonLd={[articleStructuredData("/blog/scan-lego-blind-bags")]}
      heading="Scanning LEGO blind bags and boxes"
      intro="A sealed bag hides the figure. The useful scan happens after you can see the minifigure, or when the box shows a clear picture of it."
      example={(
        <figure>
          <FigurePhoto index={0} alt={`${LOT_FIGURES[0].name} LEGO minifigure`} className="rounded-2xl" />
          <figcaption className="mt-4 text-sm leading-6 text-[var(--muted-strong)]">Identify the figure itself, then check what similar figures sold for.</figcaption>
        </figure>
      )}
      firstSection={(
        <Steps
          heading="What to do with a sealed bag"
          steps={[
            "Look at the bag or box. If the figure is fully hidden, no photo of the outside can name who is inside.",
            "If the packaging shows a clear picture of the figure, you can compare that picture with a catalog. That is still a picture of the artwork, not a scan of the figure.",
            "Open the bag, put the figure on a plain surface, and scan the figure itself.",
          ]}
        />
      )}
      questions={[
        { question: "Can a blind bag scanner see through the bag?", answer: "No. BrickValue reads the minifigure. It cannot identify a figure that is still sealed and hidden." },
        { question: "Can I scan the code on the bag?", answer: "No. BrickValue does not read a bag code to name the figure. After the bag is open, scan the figure." },
        { question: "What if the box shows the figure?", answer: "A clear printed picture can help you compare by eye. The reliable check is a photo of the actual minifigure once you have it." },
        { question: "How do I check the value after I open it?", answer: <>Scan the figure, then look at completed sales for that exact version. See <Link href="/lego-minifigure-value" className="underline underline-offset-4">LEGO minifigure values</Link>.</>, answerText: "Scan the figure, then look at completed sales for that exact version." },
      ]}
    >
      <Facts
        heading="Why sealed bags are hard to identify"
        intro="Collectible Minifigure bags are meant to hide the contents. That is the point of the pack, and it is also why a scanner cannot price the figure in advance."
        facts={[
          { name: "The figure is hidden", text: "Foil or printed bags cover the torso, face, and accessories. Those are the parts that identify the figure." },
          { name: "Series art is not the figure", text: "A checklist or a row of pictures shows the series. It does not tell you which one is in your bag." },
          { name: "Feeling the bag is unreliable", text: "Accessories and hair pieces can hint at a figure, but they are easy to misread and can be swapped later." },
          { name: "Value comes after identification", text: "You cannot price the figure until you know which catalog item it is, and whether it is complete." },
        ]}
      />
      <Note heading="What BrickValue can do">
        On iPhone, BrickValue identifies a minifigure from a photo, including more than one figure in a single photo, then shows recent sold prices. It does not identify a sealed blind bag. The <Link href="/lego-minifigure-scanner" className="underline underline-offset-4">minifigure scanner</Link> page explains the scan itself. You can also try the <Link href="/scan" className="underline underline-offset-4">web scanner</Link> with a photo of an opened figure.
      </Note>
      <Steps
        heading="After the bag is open"
        steps={[
          "Check the figure is complete: head, torso, legs, hair or helmet, and any cape or tool that belongs to it.",
          <>Scan it with BrickValue, or compare the prints by hand. The <Link href="/lego-minifigure-scanner" className="underline underline-offset-4">scanner guide</Link> lists the parts to check.</>,
          "Look at new and used sold prices separately. A figure fresh from the bag is not the same as a used figure with wear.",
          <>If you are keeping it, save it to your <Link href="/lego-collection-tracker" className="underline underline-offset-4">collection</Link>. If you may sell it, read <Link href="/blog/how-to-price-lego-before-selling" className="underline underline-offset-4">how to price LEGO before selling</Link>.</>,
        ]}
      />
      <Facts
        heading="Boxes are different from bags"
        intro="A set box and a minifigure bag are not the same problem."
        facts={[
          { name: "Set boxes", text: "The iPhone app looks up a set by the number on the box or instructions. It does not identify a set from a photo of the built model." },
          { name: "Minifigure boxes", text: "Some boxes show the figure on the front. That picture can help you compare. The figure itself is still the better scan." },
          { name: "Opened bags", text: "Once the figure is out, a clear photo on a plain background is enough to start identification." },
          { name: "A pile of opened figures", text: "The iPhone app can scan up to 60 minifigures in one photo. You check the matches before saving them." },
        ]}
      />
    </GuidePage>
  );
}
