package com.aptech.boutquetShop.service.impl;

import com.aptech.boutquetShop.dto.CheckoutDTO;
import com.aptech.boutquetShop.entities.*;
import com.aptech.boutquetShop.repositories.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.List;

@Service
public class CheckoutService {
    public static final String CASH = "By Cash";
    public static final String CARD = "Credit Card";

    @Autowired private AuthService authService;
    @Autowired private CartRepository cartRepository;
    @Autowired private CartItemsRepository cartItemsRepository;
    @Autowired private BouquetRepository bouquetRepository;
    @Autowired private OrderRepository orderRepository;
    @Autowired private OrderItemsRepository orderItemsRepository;
    @Autowired private RecipientsRepository recipientsRepository;
    @Value("${payment.card.simulation-enabled:true}")
    private boolean simulationEnabled;

    public void validateSimulatedCard(String result) {
        if (!simulationEnabled) {
            throw new IllegalArgumentException("Card simulation is disabled. Please choose cash on delivery.");
        }
        if (!"APPROVED".equals(result) && !"DECLINED".equals(result)) {
            throw new IllegalArgumentException("Choose a simulated card result: APPROVED or DECLINED.");
        }
        if ("DECLINED".equals(result)) {
            throw new IllegalArgumentException("Simulated card payment was declined. Your cart has been kept. Please try again or choose cash.");
        }
    }

    @Transactional
    public CheckoutDTO.Receipt checkout(CheckoutDTO.Request request) {
        if (request == null || (!CASH.equals(request.getPaymentMethod()) && !CARD.equals(request.getPaymentMethod()))) {
            throw new IllegalArgumentException("Choose cash on delivery or card payment.");
        }
        CheckoutDTO.Recipient recipient = request.getRecipient();
        if (recipient == null) throw new IllegalArgumentException("Delivery information is required.");
        String name = required(recipient.getName(), "Recipient name", 200);
        String address = required(recipient.getAddress(), "Delivery address", 255);
        String phone = required(recipient.getPhone(), "Phone number", 20);
        if (!phone.matches("[+0-9 ()-]{9,20}")) throw new IllegalArgumentException("Phone number is invalid.");
        String message = recipient.getMessage() == null ? "" : recipient.getMessage().trim();
        if (message.length() > 255) throw new IllegalArgumentException("Order notes must not exceed 255 characters.");
        boolean card = CARD.equals(request.getPaymentMethod());
        if (card) validateSimulatedCard(request.getSimulationResult());

        Integer userId = authService.getUserInforFromJWT().getId();
        // Serialize checkouts of the same cart, including concurrent double submissions.
        Carts cart = cartRepository.findForCheckout(userId)
            .orElseThrow(() -> new IllegalArgumentException("Your cart is empty."));
        List<CartItems> items = cartItemsRepository.findByCartId(cart.getId());
        if (items.isEmpty()) throw new IllegalArgumentException("Your cart is empty.");
        List<OrderItems> orderItems = new ArrayList<>();
        BigDecimal total = BigDecimal.ZERO;
        for (CartItems item : items) {
            if (item.getQuantity() == null || item.getQuantity() < 1 || item.getQuantity() > 999) {
                throw new IllegalArgumentException("A product quantity is invalid. Please update your cart.");
            }
            Bouquets bouquet = bouquetRepository.findById(item.getBouquetId())
                .orElseThrow(() -> new IllegalArgumentException("A product is no longer available."));
            if (!bouquet.isActive() || bouquet.getPrice() == null || !Double.isFinite(bouquet.getPrice()) || bouquet.getPrice() <= 0) {
                throw new IllegalArgumentException("A product is no longer available. Please update your cart.");
            }
            OrderItems line = new OrderItems();
            line.setBouquetId(bouquet.getId());
            line.setQuantity(item.getQuantity());
            line.setUnitPrice(bouquet.getPrice());
            orderItems.add(line);
            total = total.add(BigDecimal.valueOf(bouquet.getPrice()).multiply(BigDecimal.valueOf(item.getQuantity())));
        }
        Orders order = new Orders();
        order.setUserId(userId);
        order.setTotalAmount(total.doubleValue());
        order.setStatus("OB");
        order.setPaymentMethod(request.getPaymentMethod());
        order.setPaymentStatus(card ? "Y" : "N");
        order.setDeliveryDate(OrderProcessService.getDeliveryTime());
        order = orderRepository.saveAndFlush(order);
        for (OrderItems line : orderItems) line.setOrderId(order.getId());
        orderItemsRepository.saveAll(orderItems);
        Recipients delivery = new Recipients();
        delivery.setOrderId(order.getId());
        delivery.setName(name);
        delivery.setAddress(address);
        delivery.setPhone(phone);
        delivery.setMessage(message);
        recipientsRepository.saveAndFlush(delivery);
        cartItemsRepository.deleteAll(items);
        cartItemsRepository.flush();

        CheckoutDTO.Receipt receipt = new CheckoutDTO.Receipt();
        receipt.setOrderId(order.getId());
        receipt.setTotalAmount(order.getTotalAmount());
        receipt.setStatus(order.getStatus());
        receipt.setPaymentMethod(order.getPaymentMethod());
        receipt.setPaymentStatus(order.getPaymentStatus());
        receipt.setSimulatedPayment(card);
        return receipt;
    }

    private String required(String value, String label, int maxLength) {
        if (value == null || value.trim().isEmpty()) throw new IllegalArgumentException(label + " is required.");
        String clean = value.trim();
        if (clean.length() > maxLength) throw new IllegalArgumentException(label + " is too long.");
        return clean;
    }
}