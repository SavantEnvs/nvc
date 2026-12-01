entity top is
    constant str : string := top'path_name;
end entity;

architecture test of top is
begin

    p1: process is
    begin
        report str;
        assert str = ":top:";
        wait;
    end process;

end architecture;
