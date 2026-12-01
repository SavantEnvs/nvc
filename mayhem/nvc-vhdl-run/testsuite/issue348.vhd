entity top is
end entity;

architecture a of top is
begin
  main : process
  begin
    std.env.stop(0);
    assert False severity failure;
  end process;
end;
