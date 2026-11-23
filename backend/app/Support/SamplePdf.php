<?php

namespace App\Support;

class SamplePdf
{
    public static function build(string $title, int $pages = 1): string
    {
        $title = addslashes(mb_substr($title, 0, 60));
        $fontId = 3 + 2 * $pages;

        $pageIds = [];
        for ($i = 1; $i <= $pages; $i++) {
            $pageIds[] = 2 + 2 * $i;
        }
        $kids = implode(' ', array_map(fn ($id) => "$id 0 R", $pageIds));

        $objects = [];

        $objects[1] = '<</Type /Catalog /Pages 2 0 R >>';
        $objects[2] = "<</Type /Pages /Kids [$kids] /Count $pages >>";

        foreach ($pageIds as $index => $pageId) {
            $contentId = $pageId - 1;
            $label = $pages > 1 ? "$title - Page ".($index + 1) : $title;
            $stream = "BT /F1 18 Tf 72 720 Td ($label) Tj ET";

            $objects[$contentId] = "<< /Length ".strlen($stream)." >>\nstream\n$stream\nendstream";
            $objects[$pageId] = "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents $contentId 0 R /Resources << /Font << /F1 $fontId 0 R >> >> >>";
        }

        $objects[$fontId] = '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>';

        $pdf = "%PDF-1.4\n";
        $offsets = [];
        $count = count($objects);

        for ($id = 1; $id <= $count; $id++) {
            $offsets[$id] = strlen($pdf);
            $pdf .= "$id 0 obj\n{$objects[$id]}\nendobj\n";
        }

        $xrefPos = strlen($pdf);
        $pdf .= "xref\n0 ".($count + 1)."\n0000000000 65535 f \n";
        for ($id = 1; $id <= $count; $id++) {
            $pdf .= str_pad((string) $offsets[$id], 10, '0', STR_PAD_LEFT)." 00000 n \n";
        }
        $pdf .= "trailer << /Size ".($count + 1)." /Root 1 0 R >>\nstartxref\n$xrefPos\n%%EOF";

        return $pdf;
    }
}
