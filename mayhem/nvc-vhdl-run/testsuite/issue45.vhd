entity top is
begin
end entity top;

architecture a of top is

begin

    b: block is
    begin
        p : process
        begin
            report p'instance_name;
            report b'instance_name;
            wait;
        end process p;
    end block;

end architecture a;
