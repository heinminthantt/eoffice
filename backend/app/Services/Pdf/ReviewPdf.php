<?php

namespace App\Services\Pdf;

use setasign\Fpdi\Fpdi;

/**
 * Fpdi subclass adding ExtGState-based transparency (the standard FPDF
 * "transparency" extension technique) and smoothed vector ink helpers.
 */
class ReviewPdf extends Fpdi
{
    /** @var array<int, array{ca: float, bm: string, n?: int}> */
    protected array $extgstates = [];

    /**
     * Activate a transparency state. ca applies to fills and strokes alike;
     * bm 'Multiply' reproduces the CSS mix-blend-mode used by the viewer.
     */
    public function setAlpha(float $alpha, string $bm = 'Normal'): void
    {
        foreach ($this->extgstates as $index => $gs) {
            if ($gs['ca'] === $alpha && $gs['bm'] === $bm) {
                $this->_out('/GS'.$index.' gs');

                return;
            }
        }

        $index = count($this->extgstates);
        $this->extgstates[$index] = ['ca' => $alpha, 'bm' => $bm];
        $this->_out('/GS'.$index.' gs');
    }

    public function filledCircle(float $x, float $y, float $r): void
    {
        $k = 0.5522847498 * $r;
        $this->_out(sprintf(
            '%F %F m %F %F %F %F %F %F c %F %F %F %F %F %F c %F %F %F %F %F %F c %F %F %F %F %F %F c h f',
            $x + $r, $y,
            $x + $r, $y - $k, $x + $k, $y - $r, $x, $y - $r,
            $x - $k, $y - $r, $x - $r, $y - $k, $x - $r, $y,
            $x - $r, $y + $k, $x - $k, $y + $r, $x, $y + $r,
            $x + $k, $y + $r, $x + $r, $y + $k, $x + $r, $y
        ));
    }

    /**
     * Draw a smoothed stroke through pre-flipped PDF-space points using
     * quadratic midpoints converted to cubic Bezier operators.
     */
    public function strokeSmoothed(array $pts): void
    {
        $n = count($pts);
        if ($n === 0) {
            return;
        }

        if ($n === 1) {
            $this->_out(sprintf('q %F %F m S Q', $pts[0][0], $pts[0][1]));

            return;
        }

        // Quadratic midpoint smoothing converted to PDF cubic curves:
        //   current T, control C (= P[i]), end E (= midpoint(P[i], P[i+1]))
        //   => CP1 = T + 2/3 (C - T), CP2 = E + 2/3 (C - E)
        $buffer = sprintf('q %.5F %.5F m ', $pts[0][0], $pts[0][1]);
        $tx = $pts[0][0];
        $ty = $pts[0][1];

        for ($i = 1; $i < $n - 1; $i++) {
            $cx = $pts[$i][0];
            $cy = $pts[$i][1];
            $ex = ($pts[$i][0] + $pts[$i + 1][0]) / 2;
            $ey = ($pts[$i][1] + $pts[$i + 1][1]) / 2;

            $c1x = $tx + (2 / 3) * ($cx - $tx);
            $c1y = $ty + (2 / 3) * ($cy - $ty);
            $c2x = $ex + (2 / 3) * ($cx - $ex);
            $c2y = $ey + (2 / 3) * ($cy - $ey);

            $buffer .= sprintf('%F %F %F %F %F %F c ', $c1x, $c1y, $c2x, $c2y, $ex, $ey);
            $tx = $ex;
            $ty = $ey;
        }

        $buffer .= sprintf('%F %F l S Q', $pts[$n - 1][0], $pts[$n - 1][1]);
        $this->_out($buffer);
    }

    public function inkStyle(float $r, float $g, float $b, float $width): void
    {
        $this->_out(sprintf('%.3F %.3F %.3F RG %.3F %.3F %.3F rg %.2F w 1 J 1 j', $r, $g, $b, $r, $g, $b, $width));
    }

    protected function _putextgstates(): void
    {
        foreach ($this->extgstates as $index => $gs) {
            $this->_newobj();
            $this->extgstates[$index]['n'] = $this->n;
            $this->_put('<</Type /ExtGState /BM /'.$gs['bm'].' /CA '.$gs['ca'].' /ca '.$gs['ca'].'>>');
            $this->_put('endobj');
        }
    }

    protected function _putresources(): void
    {
        $this->_putextgstates();
        parent::_putresources();
    }

    protected function _putresourcedict(): void
    {
        parent::_putresourcedict();

        if (! empty($this->extgstates)) {
            $this->_put('/ExtGState <<');
            foreach ($this->extgstates as $index => $gs) {
                $this->_put('/GS'.$index.' '.$gs['n'].' 0 R');
            }
            $this->_put('>>');
        }
    }
}
