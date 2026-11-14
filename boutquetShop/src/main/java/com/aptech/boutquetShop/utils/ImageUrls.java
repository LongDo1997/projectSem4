package com.aptech.boutquetShop.utils;

import java.util.Arrays;
import java.util.Collections;
import java.util.List;
import java.util.stream.Collectors;

public final class ImageUrls {
    private ImageUrls() {}

    public static List<String> resolve(String source, String root) {
        if (source == null || source.trim().isEmpty()) return Collections.emptyList();
        String base = root == null ? "" : root.trim().replaceAll("/+$", "");
        return Arrays.stream(source.split(","))
            .map(String::trim)
            .filter(path -> !path.isEmpty())
            .map(path -> path.matches("(?i)^https?://.*") ? path
                : base + "/" + path.replaceAll("^/+", ""))
            .distinct()
            .collect(Collectors.toList());
    }
}
