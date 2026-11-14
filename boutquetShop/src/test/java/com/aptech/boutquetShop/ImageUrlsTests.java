package com.aptech.boutquetShop;

import com.aptech.boutquetShop.utils.ImageUrls;
import org.junit.jupiter.api.Test;
import java.util.Arrays;
import static org.junit.jupiter.api.Assertions.*;

class ImageUrlsTests {
    @Test
    void splitsAndResolvesEachImageIncludingMixedAbsoluteAndRelativePaths() {
        assertEquals(Arrays.asList("https://cdn.example/a.jpg", "http://localhost:5283/images/b.jpg", "http://localhost:5283/images/c.jpg"),
            ImageUrls.resolve(" https://cdn.example/a.jpg, /images/b.jpg,images/c.jpg, ,/images/b.jpg", "http://localhost:5283/"));
    }
    @Test
    void emptyInputProducesAnEmptyList() {
        assertTrue(ImageUrls.resolve(null, "http://localhost:5283").isEmpty());
        assertTrue(ImageUrls.resolve(" , ", "http://localhost:5283").isEmpty());
    }
}