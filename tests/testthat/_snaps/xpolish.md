# the report prints

    Code
      xpolish(zachary, xfactions(zachary, k = 4, seed = 1), seed = 1)
    Output
      POLISH PARTITION VIA LABEL PROPAGATION
      --------------------------------------------------------------------------------
      
      Allow reduction in classes:             NO
      Maximum no. of iterations:              100
      Random number seed:                     1
      Input dataset:                          zachary
      Note:                                   Relation: Connection (of 2).
      
      
      
      Nodes moved:
      
        A10  from 2 to 1
        A12  from 2 to 1
      
      A10 had equally many ties to groups 1 and 3, and was put in the lower-numbered one.
      
      Partition before and after
      
                 1 2 
                 S C 
                 t l 
                 a u 
                 r s 
                 t t 
                   e 
                   r 
                 - - 
           1 A01 1 1 
           2 A02 1 1 
           3 A03 1 1 
           4 A04 1 1 
           5 A05 2 2 
           6 A06 2 2 
           7 A07 2 2 
           8 A08 1 1 
           9 A09 3 3 
          10 A10 2 1 
          11 A11 2 2 
          12 A12 2 1 
          13 A13 1 1 
          14 A14 1 1 
          15 A15 3 3 
          16 A16 3 3 
          17 A17 2 2 
          18 A18 1 1 
          19 A19 3 3 
          20 A20 1 1 
          21 A21 3 3 
          22 A22 1 1 
          23 A23 3 3 
          24 A24 4 4 
          25 A25 4 4 
          26 A26 4 4 
          27 A27 4 4 
          28 A28 4 4 
          29 A29 4 4 
          30 A30 4 4 
          31 A31 3 3 
          32 A32 4 4 
          33 A33 3 3 
          34 A34 3 3 
      
      34 rows, 2 columns, 1 levels.
      
                         1     2     3     4     5 
                     Nodes Itera Clust Modul Modul 
                      move tions   ers arity arity 
                         d              befo  afte 
                                          re     r 
                     ----- ----- ----- ----- ----- 
           1 zachary     2     2     4 0.390 0.405 
      
      1 rows, 5 columns, 1 levels.
      

