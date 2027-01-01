# the report prints

    Code
      xmoca(zachary, xcommunities(zachary, seed = 1))
    Output
      MEASURES OF CLUSTER ADEQUACY
      --------------------------------------------------------------------------------
      
      Type of Data:                           Similarities
      Ignore diagonal values:                 YES
      Input dataset:                          zachary
      Note:                                   Relation: Connection (of 2).
      
      
      
                              1     2     3     4     5     6 
                          Clust Match  Corr Withi Modul Silho 
                            ers                 n arity uette 
                          ----- ----- ----- ----- ----- ----- 
           1      Louvain     4 0.804 0.431 0.731 0.419       
           2       Leiden     4 0.804 0.431 0.731 0.420       
           3   FastGreedy     3 0.715 0.336 0.756 0.381       
           4 GirvanNewman     5 0.811 0.422 0.692 0.401       
           5    LabelProp     3 0.711 0.367 0.821 0.402       
           6     Factions     2 0.619 0.311 0.872 0.372       
      
      6 rows, 6 columns, 1 levels.
      

---

    Code
      xmoca(campnet, "gender")
    Output
      MEASURES OF CLUSTER ADEQUACY
      --------------------------------------------------------------------------------
      
      Type of Data:                           Similarities
      Ignore diagonal values:                 YES
      Input dataset:                          campnet
      Note:                                   Directed data: all ordered pairs are used. xcommunities() symmetrizes by the maximum first, so its modularity can differ.
      
      
      
                        1     2     3     4     5     6 
                    Clust Match  Corr Withi Modul Silho 
                      ers                 n arity uette 
                    ----- ----- ----- ----- ----- ----- 
           1 gender     2 0.641 0.330 0.833 0.329       
      
      1 rows, 6 columns, 1 levels.
      

