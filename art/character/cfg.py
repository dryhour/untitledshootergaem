"""Which character is being built: SEX=m (default) or SEX=f. Both use the male skeleton, so animations and the hitbox are shared."""
import os
SEX=os.environ.get("SEX","m"); F=SEX=="f"; T="_f" if F else ""; OUT="PlayerBaseFemale" if F else "PlayerBase"
