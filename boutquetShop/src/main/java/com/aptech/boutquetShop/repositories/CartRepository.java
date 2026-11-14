package com.aptech.boutquetShop.repositories;


import com.aptech.boutquetShop.entities.Carts;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import javax.persistence.LockModeType;

import java.util.Optional;

public interface CartRepository extends JpaRepository<Carts,Integer> {
    Optional<Carts> findByUserId(Integer userId);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select c from Carts c where c.userId = :userId")
    Optional<Carts> findForCheckout(@Param("userId") Integer userId);
}
