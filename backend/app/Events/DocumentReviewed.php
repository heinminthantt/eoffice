<?php

namespace App\Events;

use App\Models\DocumentReview;
use Illuminate\Foundation\Events\Dispatchable;
use Illuminate\Queue\SerializesModels;

class DocumentReviewed
{
    use Dispatchable, SerializesModels;

    public function __construct(public DocumentReview $review) {}
}
