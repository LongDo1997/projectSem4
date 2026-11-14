package com.aptech.boutquetShop.dto;

import lombok.Data;

public class CheckoutDTO {
    @Data
    public static class Request {
        private String paymentMethod;
        private Recipient recipient;
        // Demo only: APPROVED or DECLINED. Never send real card details.
        private String simulationResult;
    }

    @Data
    public static class Recipient {
        private String name;
        private String address;
        private String phone;
        private String message;
    }

    @Data
    public static class Receipt {
        private Integer orderId;
        private Double totalAmount;
        private String status;
        private String paymentMethod;
        private String paymentStatus;
        private boolean simulatedPayment;
    }
}