import { titleLinkRenderer, initGrid, countLinkClicks } from "../gridkit/utils.js";


const columns = [
    {
        headerName: "#",
        valueGetter: params => params.node.rowIndex + 1,
        maxWidth: 75,
        sortable: false,
        filter: false,
    },
    {
        field: "title",
        cellRenderer: titleLinkRenderer,
        minWidth: 500,
        maxWidth: 600,
        tooltipValueGetter: params => params.value,
    },
    { field: "topic" },
    { field: "type of content" },
    { field: "language" },
    {
        field: "author",
        minWidth: 200,
        maxWidth: 600,
    },
    {
        field: "comment",
        minWidth: 300,
        maxWidth: 600,
        tooltipField: "comment",
    },
];


const rowClassRules = {
    "row-background-grey": "data.comment == 'FRIN'",
};


const page = document.getElementById("page");
// drop the "Loading…" placeholder of index.html
page.replaceChildren();


initGrid(page, {
    columns,
    rowClassRules,
    // absolute: the data lives in object storage, apart from wherever the site is served
    dataUrl: "https://storage.yandexcloud.net/lookmomimadataengineer/data/latest.json",
});


countLinkClicks(page);
