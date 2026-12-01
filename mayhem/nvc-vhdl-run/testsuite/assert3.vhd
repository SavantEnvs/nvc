entity top is
begin
    l : assert (false)
        report "should assert"
        severity note;
end entity top;

architecture a of top is
begin
end architecture a;
