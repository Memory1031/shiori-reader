/// Written only by the parser into the generated presentation head.
const epubSinglePageFitMarker =
    '<meta name="shiori-epub-layout" content="single-page">';

bool epubPresentationRequiresFit(String document) =>
    document.contains('<meta charset="utf-8">\n$epubSinglePageFitMarker\n');
