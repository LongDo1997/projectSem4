package com.aptech.boutquetShop;

import com.aptech.boutquetShop.api.controllers.BouquetController;
import com.aptech.boutquetShop.api.controllers.OccasionController;
import com.aptech.boutquetShop.api.controllers.CartController;
import com.aptech.boutquetShop.api.controllers.OrderController;
import com.aptech.boutquetShop.service.impl.CheckoutService;
import com.aptech.boutquetShop.service.impl.OrderService;
import com.aptech.boutquetShop.service.impl.OrderProcessService;
import com.aptech.boutquetShop.dto.CheckoutDTO;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import com.aptech.boutquetShop.config.security.SecurityConfig;
import com.aptech.boutquetShop.config.security.JWTAuthenticationFilter;
import com.aptech.boutquetShop.config.security.JWTProvider;
import com.aptech.boutquetShop.config.security.JwtAuthEntryPoint;
import com.aptech.boutquetShop.service.impl.AuthService;
import com.aptech.boutquetShop.service.impl.BouquetService;
import com.aptech.boutquetShop.service.impl.OccasionService;
import com.aptech.boutquetShop.service.impl.CartService;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.context.annotation.Import;
import org.springframework.security.test.context.support.WithMockUser;
import org.springframework.test.web.servlet.MockMvc;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest({BouquetController.class, OccasionController.class, CartController.class, OrderController.class})
@Import({SecurityConfig.class, JWTAuthenticationFilter.class, JwtAuthEntryPoint.class})
class CatalogSecurityTests {
    @Autowired MockMvc mvc;
    @MockBean AuthService authService;
    @MockBean JWTProvider jwtProvider;
    @MockBean BouquetService bouquetService;
    @MockBean OccasionService occasionService;
    @MockBean CartService cartService;
    @MockBean CheckoutService checkoutService;
    @MockBean OrderService orderService;
    @MockBean OrderProcessService orderProcessService;

    @ParameterizedTest
    @ValueSource(strings = {"/api/v1/bouquet", "/api/v1/bouquet/detail/7", "/api/v1/occasion/all",
        "/api/v1/bouquet/anonymous/all", "/api/v1/bouquet/anonymous/detail/7", "/api/v1/occasion/anonymous/all"})
    void guestsCanBrowseCatalog(String path) throws Exception {
        mvc.perform(get(path)).andExpect(status().isOk());
    }

    @ParameterizedTest
    @ValueSource(strings = {"/api/v1/cart/update", "/api/v1/cart/delete", "/api/v1/cart/clear"})
    void guestsCannotChangeCart(String path) throws Exception {
        mvc.perform(post(path)).andExpect(status().isUnauthorized());
    }

    @Test
    void guestsCannotReadCart() throws Exception {
        mvc.perform(get("/api/v1/cart")).andExpect(status().isUnauthorized());
    }

    @Test
    @WithMockUser
    void signedInCustomersCanAddToCart() throws Exception {
        mvc.perform(post("/api/v1/cart/update").param("bouquetId", "7").param("quantity", "1"))
            .andExpect(status().isOk());
    }
    @Test
    void guestsCannotCheckout() throws Exception {
        mvc.perform(post("/api/v1/order/checkout").contentType("application/json").content("{}"))
            .andExpect(status().isUnauthorized());
    }

    @Test
    @WithMockUser
    void checkoutReturnsSavedReceipt() throws Exception {
        CheckoutDTO.Receipt receipt = new CheckoutDTO.Receipt();
        receipt.setOrderId(42);
        receipt.setTotalAmount(1380000.0);
        receipt.setPaymentMethod("By Cash");
        receipt.setPaymentStatus("N");
        when(checkoutService.checkout(any())).thenReturn(receipt);
        mvc.perform(post("/api/v1/order/checkout").contentType("application/json")
            .content("{\"paymentMethod\":\"By Cash\",\"recipient\":{\"name\":\"Customer\",\"address\":\"Hanoi\",\"phone\":\"0901234567\"}}"))
            .andExpect(status().isOk()).andExpect(jsonPath("$.code").value(20000))
            .andExpect(jsonPath("$.data.orderId").value(42))
            .andExpect(jsonPath("$.data.paymentStatus").value("N"));
    }

    @Test
    @WithMockUser
    void declinedCardReturnsAnApplicationError() throws Exception {
        when(checkoutService.checkout(any())).thenThrow(new IllegalArgumentException("Simulated card payment was declined."));
        mvc.perform(post("/api/v1/order/checkout").contentType("application/json").content("{}"))
            .andExpect(status().isOk()).andExpect(jsonPath("$.code").value(10000))
            .andExpect(jsonPath("$.message").value("Simulated card payment was declined."));
    }

    @Test
    @WithMockUser
    void checkoutPersistenceErrorsDoNotExposeDatabaseDetails() throws Exception {
        when(checkoutService.checkout(any())).thenThrow(new IllegalStateException("Database internals"));
        mvc.perform(post("/api/v1/order/checkout").contentType("application/json").content("{}"))
            .andExpect(status().isOk()).andExpect(jsonPath("$.code").value(10000))
            .andExpect(jsonPath("$.message").value("Unable to place the order. Your cart has been kept. Please try again."));
    }
}
